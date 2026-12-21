package com.hms.web;

import com.hms.common.ApiException;
import com.hms.common.Current;
import com.hms.common.Perms;
import com.hms.common.Sections;
import com.hms.config.HmsProperties;
import com.hms.domain.*;
import com.hms.repo.*;
import com.hms.service.AuditService;
import com.hms.service.SequenceService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import lombok.RequiredArgsConstructor;
import org.springframework.core.io.PathResource;
import org.springframework.core.io.Resource;
import org.springframework.http.*;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.nio.file.*;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.*;

/**
 * Recruitment for each section: job vacancies, candidates and their CVs, interview invitations and hiring.
 * A section administrator only sees and manages their own section; the Super Administrator sees all.
 */
@RestController
@RequestMapping("/api/recruitment")
@PreAuthorize("hasAuthority('" + Perms.RECRUIT_MANAGE + "')")
@RequiredArgsConstructor
public class RecruitmentController {
    private static final Set<String> CV_TYPES = Set.of("application/pdf", "image/jpeg", "image/png", "application/msword",
            "application/vnd.openxmlformats-officedocument.wordprocessingml.document");
    private static final List<String> STATUSES = List.of("NEW", "SHORTLISTED", "INTERVIEW", "OFFERED", "HIRED", "REJECTED");

    private final JobVacancyRepo vacancies;
    private final JobCandidateRepo candidates;
    private final DepartmentRepo departments;
    private final EmployeeRepo employees;
    private final SequenceService seq;
    private final HmsProperties props;
    private final AuditService audit;

    public record VacancyRequest(@NotBlank @Size(max = 120) String title, String section, Long departmentId,
                                 @Min(1) @Max(100) Integer positions, String description, LocalDate closingDate, String status) {}
    public record CandidateUpdate(String status, String reviewNotes, @Min(1) @Max(5) Integer rating,
                                  LocalDateTime interviewAt, @Size(max = 160) String interviewLocation, Boolean contacted) {}
    public record HireRequest(@NotBlank String designation, Long departmentId, LocalDate joinDate) {}

    // ───── Vacancies ─────
    @GetMapping("/vacancies")
    public List<Map<String, Object>> listVacancies() {
        String mine = Sections.mine();
        List<JobVacancy> list = mine == null ? vacancies.findAllByOrderByCreatedAtDesc() : vacancies.findBySectionOrderByCreatedAtDesc(mine);
        List<JobCandidate> all = candidates.findAllByOrderByCreatedAtDesc();
        List<Map<String, Object>> out = new ArrayList<>();
        for (JobVacancy v : list) {
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("vacancy", v);
            m.put("sectionTitle", Sections.TITLES.get(v.getSection()));
            List<JobCandidate> c = all.stream().filter(x -> x.getVacancy().getId().equals(v.getId())).toList();
            m.put("candidates", c.size());
            m.put("newCandidates", c.stream().filter(x -> "NEW".equals(x.getStatus())).count());
            m.put("interviews", c.stream().filter(x -> "INTERVIEW".equals(x.getStatus())).count());
            m.put("hired", c.stream().filter(x -> "HIRED".equals(x.getStatus())).count());
            out.add(m);
        }
        return out;
    }

    @PostMapping("/vacancies")
    @Transactional
    public JobVacancy createVacancy(@Valid @RequestBody VacancyRequest r) {
        JobVacancy v = new JobVacancy();
        v.setCreatedBy(Current.username());
        applyVacancy(v, r);
        vacancies.save(v);
        audit.record(Current.principal().id(), Current.username(), "CREATE", "Vacancy", String.valueOf(v.getId()), v.getTitle(), null);
        return v;
    }

    @PutMapping("/vacancies/{id}")
    @Transactional
    public JobVacancy updateVacancy(@PathVariable Long id, @Valid @RequestBody VacancyRequest r) {
        JobVacancy v = vacancy(id);
        applyVacancy(v, r);
        return v;
    }

    private void applyVacancy(JobVacancy v, VacancyRequest r) {
        String mine = Sections.mine();
        String section = mine != null ? mine : r.section();
        if (!Sections.isSection(section)) throw ApiException.bad("Choose the section for this vacancy");
        v.setSection(section);
        v.setTitle(r.title().trim());
        v.setDepartment(r.departmentId() == null ? null : departments.findById(r.departmentId()).orElseThrow(() -> ApiException.notFound("Department")));
        v.setPositions(r.positions() == null ? 1 : r.positions());
        v.setDescription(r.description());
        v.setClosingDate(r.closingDate());
        if (r.status() != null) {
            if (!List.of("OPEN", "CLOSED").contains(r.status())) throw ApiException.bad("Status must be OPEN or CLOSED");
            v.setStatus(r.status());
        }
    }

    // ───── Candidates ─────
    @GetMapping("/vacancies/{id}/candidates")
    public List<JobCandidate> listCandidates(@PathVariable Long id) {
        vacancy(id);
        return candidates.findByVacancyIdOrderByCreatedAtDesc(id);
    }

    /** Add a candidate with their CV (PDF, Word, JPEG or PNG). */
    @PostMapping(value = "/vacancies/{id}/candidates", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @Transactional
    public JobCandidate addCandidate(@PathVariable Long id, @RequestParam String fullName, @RequestParam(required = false) String phone,
                                     @RequestParam(required = false) String email, @RequestParam(required = false) String reviewNotes,
                                     @RequestParam(value = "cv", required = false) MultipartFile cv) throws IOException {
        JobVacancy v = vacancy(id);
        if (fullName == null || fullName.isBlank()) throw ApiException.bad("Enter the candidate's name");
        if ((phone == null || phone.isBlank()) && (email == null || email.isBlank()))
            throw ApiException.bad("Enter a phone number or an email so the candidate can be contacted");
        if (phone != null && !phone.isBlank() && !phone.replaceAll("[\\s-]", "").matches("^\\+?[0-9]{9,15}$"))
            throw ApiException.bad("Enter a valid phone number");
        JobCandidate c = new JobCandidate();
        c.setVacancy(v);
        c.setFullName(fullName.trim());
        c.setPhone(phone == null || phone.isBlank() ? null : phone.trim());
        c.setEmail(email == null || email.isBlank() ? null : email.trim());
        c.setReviewNotes(reviewNotes);
        if (cv != null && !cv.isEmpty()) storeCv(c, cv);
        return candidates.save(c);
    }

    @PostMapping(value = "/candidates/{id}/cv", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @Transactional
    public JobCandidate replaceCv(@PathVariable Long id, @RequestParam("cv") MultipartFile cv) throws IOException {
        JobCandidate c = candidate(id);
        if (cv.isEmpty()) throw ApiException.bad("The file is empty");
        storeCv(c, cv);
        return c;
    }

    private void storeCv(JobCandidate c, MultipartFile cv) throws IOException {
        String type = cv.getContentType() == null ? "" : cv.getContentType();
        if (!CV_TYPES.contains(type)) throw ApiException.bad("CVs can be PDF, Word, JPEG or PNG files");
        String original = Paths.get(Objects.requireNonNullElse(cv.getOriginalFilename(), "cv")).getFileName().toString();
        String ext = original.contains(".") ? original.substring(original.lastIndexOf('.')).toLowerCase().replaceAll("[^.a-z0-9]", "") : "";
        String stored = "cv-" + UUID.randomUUID() + ext;
        Path dir = cvDir();
        Files.createDirectories(dir);
        Files.copy(cv.getInputStream(), dir.resolve(stored), StandardCopyOption.REPLACE_EXISTING);
        c.setCvFileName(original);
        c.setCvStoredName(stored);
        c.setCvContentType(type);
    }

    @GetMapping("/candidates/{id}/cv")
    public ResponseEntity<Resource> cv(@PathVariable Long id) {
        JobCandidate c = candidate(id);
        if (c.getCvStoredName() == null) throw ApiException.notFound("CV");
        Path path = cvDir().resolve(c.getCvStoredName());
        if (!Files.exists(path)) throw ApiException.notFound("CV file");
        return ResponseEntity.ok().contentType(MediaType.parseMediaType(c.getCvContentType()))
                .header(HttpHeaders.CONTENT_DISPOSITION, ContentDisposition.attachment().filename(c.getCvFileName()).build().toString())
                .body(new PathResource(path));
    }

    /** Review (status, notes, rating) and interview invitation (time, place, contacted). */
    @PatchMapping("/candidates/{id}")
    @Transactional
    public JobCandidate update(@PathVariable Long id, @Valid @RequestBody CandidateUpdate r) {
        JobCandidate c = candidate(id);
        if ("HIRED".equals(c.getStatus())) throw ApiException.bad("This candidate has already been hired");
        if (r.status() != null) {
            if (!STATUSES.contains(r.status()) || "HIRED".equals(r.status())) throw ApiException.bad("Use Hire to hire a candidate");
            c.setStatus(r.status());
        }
        if (r.reviewNotes() != null) c.setReviewNotes(r.reviewNotes());
        if (r.rating() != null) c.setRating(r.rating());
        if (r.interviewAt() != null) {
            c.setInterviewAt(r.interviewAt());
            c.setInterviewLocation(r.interviewLocation());
            c.setStatus("INTERVIEW");
        }
        if (Boolean.TRUE.equals(r.contacted())) c.setContactedAt(LocalDateTime.now());
        return c;
    }

    /** Hire: the candidate becomes an employee of the vacancy's section. */
    @PostMapping("/candidates/{id}/hire")
    @Transactional
    public JobCandidate hire(@PathVariable Long id, @Valid @RequestBody HireRequest r) {
        JobCandidate c = candidate(id);
        if ("HIRED".equals(c.getStatus())) throw ApiException.bad("Already hired");
        if ("REJECTED".equals(c.getStatus())) throw ApiException.bad("This candidate was rejected");
        String[] parts = c.getFullName().trim().split("\\s+", 2);
        Employee e = new Employee();
        e.setEmployeeNo(seq.next("employee", "EMP-"));
        e.setFirstName(parts[0]);
        e.setLastName(parts.length > 1 ? parts[1] : "-");
        e.setPhone(c.getPhone());
        e.setEmail(c.getEmail());
        e.setDesignation(r.designation().trim());
        Long dept = r.departmentId() != null ? r.departmentId() : (c.getVacancy().getDepartment() == null ? null : c.getVacancy().getDepartment().getId());
        e.setDepartment(dept == null ? null : departments.findById(dept).orElseThrow(() -> ApiException.notFound("Department")));
        e.setJoinDate(r.joinDate() == null ? LocalDate.now() : r.joinDate());
        e.setSection(c.getVacancy().getSection());
        employees.save(e);
        c.setEmployee(e);
        c.setStatus("HIRED");
        audit.record(Current.principal().id(), Current.username(), "HIRE", "Candidate", String.valueOf(c.getId()), c.getFullName() + " -> " + e.getEmployeeNo(), null);
        return c;
    }

    @DeleteMapping("/candidates/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Transactional
    public void delete(@PathVariable Long id) {
        JobCandidate c = candidate(id);
        if ("HIRED".equals(c.getStatus())) throw ApiException.bad("Hired candidates are kept for the record");
        if (c.getCvStoredName() != null) {
            try {
                Files.deleteIfExists(cvDir().resolve(c.getCvStoredName()));
            } catch (IOException ignored) {
                // the record is removed even if the file cannot be
            }
        }
        candidates.delete(c);
    }

    private Path cvDir() {
        return Paths.get(props.uploadDir()).toAbsolutePath().normalize().resolve("cv");
    }

    private JobVacancy vacancy(Long id) {
        JobVacancy v = vacancies.findById(id).orElseThrow(() -> ApiException.notFound("Vacancy"));
        Sections.check(v.getSection());
        return v;
    }

    private JobCandidate candidate(Long id) {
        JobCandidate c = candidates.findById(id).orElseThrow(() -> ApiException.notFound("Candidate"));
        Sections.check(c.getVacancy().getSection());
        return c;
    }
}