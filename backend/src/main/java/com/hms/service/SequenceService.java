package com.hms.service;

import com.hms.domain.Sequence;
import com.hms.repo.SequenceRepo;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/** Generates numbers like HMS-000001, INV-000001. Row lock keeps them unique under concurrency. */
@Service
@RequiredArgsConstructor
public class SequenceService {
    private final SequenceRepo repo;

    @Transactional(propagation = Propagation.REQUIRED)
    public String next(String name, String prefix) {
        Sequence s = repo.lock(name).orElseGet(() -> {
            Sequence n = new Sequence();
            n.setName(name);
            return repo.saveAndFlush(n);
        });
        long v = s.getNextValue();
        s.setNextValue(v + 1);
        return prefix + String.format("%06d", v);
    }
}
