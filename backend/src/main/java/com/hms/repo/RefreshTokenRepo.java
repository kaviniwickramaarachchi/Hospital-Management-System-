package com.hms.repo;

import com.hms.domain.*;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.domain.*;
import org.springframework.data.repository.query.Param;
import jakarta.persistence.LockModeType;
import java.time.*;
import java.util.*;

public interface RefreshTokenRepo extends JpaRepository<RefreshToken, Long> {
    Optional<RefreshToken> findByTokenHashAndRevokedAtIsNull(String hash);
    @Modifying @Query("update RefreshToken r set r.revokedAt = CURRENT_TIMESTAMP where r.user.id = :userId and r.revokedAt is null") void revokeAll(@Param("userId") Long userId);
    @Modifying @Query("delete from RefreshToken r where r.user.id = :userId") void deleteByUserId(@Param("userId") Long userId);
}
