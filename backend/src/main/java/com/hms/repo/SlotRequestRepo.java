package com.hms.repo;

import com.hms.domain.SlotRequest;
import org.springframework.data.jpa.repository.JpaRepository;

import java.time.LocalDateTime;
import java.util.List;

public interface SlotRequestRepo extends JpaRepository<SlotRequest, Long> {
    List<SlotRequest> findByStatusOrderByCreatedAtAsc(String status);
    List<SlotRequest> findTop100ByStatusNotOrderByUpdatedAtDesc(String status);
    long countByStatus(String status);
    long countByIpAndCreatedAtAfter(String ip, LocalDateTime after);
}