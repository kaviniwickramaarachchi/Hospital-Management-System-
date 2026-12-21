package com.hms.repo;

import com.hms.domain.*;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.domain.*;
import org.springframework.data.repository.query.Param;
import jakarta.persistence.LockModeType;
import java.time.*;
import java.util.*;

public interface EmployeeRepo extends JpaRepository<Employee, Long> {
    @Query("select e from Employee e where (:q is null or lower(concat(e.firstName,' ',e.lastName)) like lower(concat('%',:q,'%')) or e.employeeNo like concat('%',:q,'%') or e.designation like concat('%',:q,'%')) and (:deptId is null or e.department.id = :deptId) order by e.firstName") List<Employee> search(@Param("q") String q, @Param("deptId") Long deptId);
    List<Employee> findByStatus(Enums.EmployeeStatus status);
    long countByStatus(Enums.EmployeeStatus status);
}
