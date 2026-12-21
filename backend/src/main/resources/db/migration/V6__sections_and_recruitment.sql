-- Sections: each employee belongs to one section, managed by that section's administrator
-- (IT, MEDICAL = medical and hospital staff, ACCOUNTING). Empty = Super Administrator only.
ALTER TABLE employees ADD COLUMN section VARCHAR(20) NULL;

UPDATE employees SET section = 'MEDICAL'
 WHERE department_id IN (SELECT id FROM departments WHERE code IN ('OPD','MED','SUR','PED','OBG','LAB','PHA'));
UPDATE employees e JOIN users u ON u.employee_id = e.id JOIN roles r ON r.id = u.role_id
   SET e.section = 'ACCOUNTING' WHERE r.name IN ('ACCOUNTANT');
UPDATE employees e JOIN users u ON u.employee_id = e.id JOIN roles r ON r.id = u.role_id
   SET e.section = 'MEDICAL' WHERE r.name IN ('DOCTOR','NURSE','LAB_TECHNICIAN','PHARMACIST','RECEPTIONIST');

INSERT INTO departments (code, name, description, created_at, updated_at)
SELECT 'IT', 'IT Department', 'Information technology and systems', NOW(6), NOW(6)
 WHERE NOT EXISTS (SELECT 1 FROM departments WHERE code = 'IT');
INSERT INTO departments (code, name, description, created_at, updated_at)
SELECT 'ACC', 'Accounting Department', 'Accounts, billing and audit', NOW(6), NOW(6)
 WHERE NOT EXISTS (SELECT 1 FROM departments WHERE code = 'ACC');

-- Recruitment: job vacancies per section and the candidates who applied
CREATE TABLE job_vacancies (
    id            BIGINT AUTO_INCREMENT PRIMARY KEY,
    section       VARCHAR(20)  NOT NULL,
    title         VARCHAR(120) NOT NULL,
    department_id BIGINT       NULL,
    positions     INT          NOT NULL,
    description   TEXT         NULL,
    closing_date  DATE         NULL,
    status        VARCHAR(20)  NOT NULL,
    created_by    VARCHAR(60)  NULL,
    created_at    DATETIME(6)  NOT NULL,
    updated_at    DATETIME(6)  NOT NULL,
    CONSTRAINT fk_vacancy_department FOREIGN KEY (department_id) REFERENCES departments (id)
);

CREATE TABLE job_candidates (
    id                 BIGINT AUTO_INCREMENT PRIMARY KEY,
    vacancy_id         BIGINT       NOT NULL,
    full_name          VARCHAR(120) NOT NULL,
    phone              VARCHAR(20)  NULL,
    email              VARCHAR(120) NULL,
    cv_file_name       VARCHAR(255) NULL,
    cv_stored_name     VARCHAR(80)  NULL,
    cv_content_type    VARCHAR(100) NULL,
    review_notes       TEXT         NULL,
    rating             INT          NULL,
    status             VARCHAR(20)  NOT NULL,
    interview_at       DATETIME(6)  NULL,
    interview_location VARCHAR(160) NULL,
    contacted_at       DATETIME(6)  NULL,
    employee_id        BIGINT       NULL,
    created_at         DATETIME(6)  NOT NULL,
    updated_at         DATETIME(6)  NOT NULL,
    CONSTRAINT fk_candidate_vacancy FOREIGN KEY (vacancy_id) REFERENCES job_vacancies (id),
    CONSTRAINT fk_candidate_employee FOREIGN KEY (employee_id) REFERENCES employees (id)
);