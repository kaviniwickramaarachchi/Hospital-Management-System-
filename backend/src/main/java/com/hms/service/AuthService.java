package com.hms.service;

import com.hms.common.ApiException;
import com.hms.config.HmsProperties;
import com.hms.config.JwtService;
import com.hms.domain.Patient;
import com.hms.domain.RefreshToken;
import com.hms.domain.User;
import com.hms.repo.RefreshTokenRepo;
import com.hms.repo.RoleRepo;
import com.hms.repo.UserRepo;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.time.LocalDateTime;
import java.util.Base64;
import java.util.HexFormat;
import java.util.Map;

@Service
@RequiredArgsConstructor
public class AuthService {
    private final UserRepo users;
    private final RoleRepo roles;
    private final RefreshTokenRepo refreshTokens;
    private final PasswordEncoder encoder;
    private final JwtService jwt;
    private final AuditService audit;
    private final HmsProperties props;
    private final SecureRandom random = new SecureRandom();

    /** Password rule: at least 8 characters with a letter and a digit. */
    public static void checkPasswordStrength(String pw) {
        if (pw == null || pw.length() < 8 || !pw.matches(".*[A-Za-z].*") || !pw.matches(".*\\d.*")) {
            throw ApiException.bad("Password must be at least 8 characters and contain letters and numbers");
        }
    }

    @Transactional(noRollbackFor = ApiException.class)
    public Map<String, Object> login(String username, String password, String ip) {
        User u = users.findByUsername(username == null ? "" : username.trim()).orElse(null);
        ApiException invalid = new ApiException(HttpStatus.UNAUTHORIZED, "Invalid username or password");
        if (u == null) {
            audit.record(null, username, "LOGIN_FAILED", "auth", null, "Unknown user", ip);
            throw invalid;
        }
        if (!u.isActive() && !u.isPendingApproval()) throw new ApiException(HttpStatus.UNAUTHORIZED, "This account is disabled. Contact the administrator.");
        if (u.getLockedUntil() != null && u.getLockedUntil().isAfter(LocalDateTime.now())) {
            throw new ApiException(HttpStatus.UNAUTHORIZED,
                    "Account locked after too many failed attempts. Try again after " + u.getLockedUntil().toLocalTime().withNano(0) + ".");
        }
        if (!encoder.matches(password == null ? "" : password, u.getPasswordHash())) {
            int failed = u.getFailedLoginCount() + 1;
            if (failed >= props.security().maxFailedLogins()) {
                u.setLockedUntil(LocalDateTime.now().plusMinutes(props.security().lockMinutes()));
                u.setFailedLoginCount(0);
                audit.record(u.getId(), u.getUsername(), "ACCOUNT_LOCKED", "auth", String.valueOf(u.getId()), "Locked after " + failed + " failed logins", ip);
            } else {
                u.setFailedLoginCount(failed);
            }
            users.save(u);
            audit.record(u.getId(), u.getUsername(), "LOGIN_FAILED", "auth", String.valueOf(u.getId()), "Wrong password", ip);
            throw invalid;
        }
        u.setFailedLoginCount(0);
        u.setLockedUntil(null);
        if (u.isPendingApproval()) {
            users.save(u);
            throw new ApiException(HttpStatus.FORBIDDEN, "Your login request is waiting for approval by the reception desk. You can sign in once it is approved.");
        }
        u.setLastLoginAt(LocalDateTime.now());
        users.save(u);
        audit.record(u.getId(), u.getUsername(), "LOGIN", "auth", String.valueOf(u.getId()), null, ip);
        return tokens(u);
    }

    @Transactional
    public Map<String, Object> refresh(String token) {
        if (token == null) throw new ApiException(HttpStatus.UNAUTHORIZED, "Please sign in again");
        RefreshToken rt = refreshTokens.findByTokenHashAndRevokedAtIsNull(sha256(token))
                .filter(t -> t.getExpiresAt().isAfter(LocalDateTime.now()))
                .orElseThrow(() -> new ApiException(HttpStatus.UNAUTHORIZED, "Session expired. Please sign in again."));
        rt.setRevokedAt(LocalDateTime.now()); // rotate
        User u = rt.getUser();
        if (!u.isActive()) throw new ApiException(HttpStatus.UNAUTHORIZED, "This account is disabled");
        return tokens(u);
    }

    @Transactional
    public void logout(Long userId, String username, String token, String ip) {
        if (token != null) {
            refreshTokens.findByTokenHashAndRevokedAtIsNull(sha256(token)).ifPresent(t -> t.setRevokedAt(LocalDateTime.now()));
        }
        audit.record(userId, username, "LOGOUT", "auth", String.valueOf(userId), null, ip);
    }

    @Transactional
    public void changePassword(Long userId, String current, String next) {
        User u = users.findById(userId).orElseThrow(() -> ApiException.notFound("User"));
        if (!encoder.matches(current, u.getPasswordHash())) throw ApiException.bad("Current password is incorrect");
        if (current.equals(next)) throw ApiException.bad("New password must be different from the current one");
        checkPasswordStrength(next);
        u.setPasswordHash(encoder.encode(next));
        u.setMustChangePassword(false);
        refreshTokens.revokeAll(userId);
    }

    /**
     * Creates a patient-portal login (role PATIENT) for a patient record. Used by staff for an existing patient,
     * and by self-registration for a brand-new record. A patient can have only one login.
     */
    @Transactional
    public User createPatientLogin(Patient p, String username, String password, boolean mustChange) {
        String name = username == null ? "" : username.trim();
        if (!name.matches("^[A-Za-z0-9._-]{4,40}$"))
            throw ApiException.bad("Username must be 4 to 40 letters, numbers, dots, dashes or underscores");
        if (users.existsByUsername(name)) throw ApiException.conflict("That username is already taken");
        if (users.findByPatientId(p.getId()).isPresent()) throw ApiException.conflict("This patient already has a portal login");
        checkPasswordStrength(password);
        User u = new User();
        u.setUsername(name);
        u.setFullName(p.getFullName());
        u.setPasswordHash(encoder.encode(password));
        u.setRole(roles.findByName("PATIENT").orElseThrow(() -> new IllegalStateException("PATIENT role missing")));
        u.setPatient(p);
        u.setMustChangePassword(mustChange);
        return users.save(u);
    }

    public Map<String, Object> userInfo(User u) {
        boolean patient = "PATIENT".equals(u.getRole().getName());
        return Map.of(
                "id", u.getId(),
                "username", u.getUsername(),
                "fullName", u.getFullName(),
                "role", u.getRole().getName(),
                // Admin, Staff or Patient: decides which dashboard the app opens
                "portal", patient ? "PATIENT" : "ADMIN".equals(u.getRole().getName()) ? "ADMIN" : "STAFF",
                "permissions", patient ? java.util.Set.of() : u.getRole().getPermissions(),
                "mustChangePassword", u.isMustChangePassword(),
                "employeeId", u.getEmployee() == null ? 0 : u.getEmployee().getId(),
                "patientId", u.getPatient() == null ? 0 : u.getPatient().getId());
    }

    private Map<String, Object> tokens(User u) {
        byte[] b = new byte[48];
        random.nextBytes(b);
        String refresh = Base64.getUrlEncoder().withoutPadding().encodeToString(b);
        RefreshToken rt = new RefreshToken();
        rt.setUser(u);
        rt.setTokenHash(sha256(refresh));
        rt.setExpiresAt(LocalDateTime.now().plusHours(props.jwt().refreshHours()));
        refreshTokens.save(rt);
        return Map.of(
                "accessToken", jwt.issue(u),
                "refreshToken", refresh,
                "expiresInSeconds", props.jwt().accessMinutes() * 60,
                "user", userInfo(u));
    }

    static String sha256(String s) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(s.getBytes(StandardCharsets.UTF_8)));
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }
}
