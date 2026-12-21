package com.hms.config;

import com.hms.domain.User;
import io.jsonwebtoken.Claims;
import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.security.Keys;
import org.springframework.stereotype.Service;

import javax.crypto.SecretKey;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Date;
import java.util.List;

@Service
public class JwtService {
    private final SecretKey key;
    private final int accessMinutes;

    public JwtService(HmsProperties props) {
        this.key = Keys.hmacShaKeyFor(props.jwt().secret().getBytes(StandardCharsets.UTF_8));
        this.accessMinutes = props.jwt().accessMinutes();
    }

    public String issue(User u) {
        Instant now = Instant.now();
        return Jwts.builder()
                .subject(String.valueOf(u.getId()))
                .claim("username", u.getUsername())
                .claim("name", u.getFullName())
                .claim("role", u.getRole().getName())
                // Patients never carry staff permissions, whatever is stored on their role
                .claim("perms", "PATIENT".equals(u.getRole().getName()) ? new ArrayList<String>() : new ArrayList<>(u.getRole().getPermissions()))
                .issuedAt(Date.from(now))
                .expiration(Date.from(now.plusSeconds(accessMinutes * 60L)))
                .signWith(key)
                .compact();
    }

    public Claims parse(String token) {
        return Jwts.parser().verifyWith(key).build().parseSignedClaims(token).getPayload();
    }

    @SuppressWarnings("unchecked")
    public static List<String> perms(Claims c) {
        Object p = c.get("perms");
        return p instanceof List<?> l ? (List<String>) l : List.of();
    }
}
