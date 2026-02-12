package com.spamfinder.controller;

import org.springframework.web.bind.annotation.*;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

@RestController
@RequestMapping("/api/v1")
public class SyncController {

    // Simple in-memory store for demo purposes
    private final Map<String, Long> globalStats = new ConcurrentHashMap<>();

    // DTO for receiving stats (Java 11 compatible POJO)
    public static class StatsDto {
        private int spamDetected;
        private int hamDetected;
        private Map<String, Double> modelConfidenceAvg;

        public StatsDto() {
        }

        public StatsDto(int spamDetected, int hamDetected, Map<String, Double> modelConfidenceAvg) {
            this.spamDetected = spamDetected;
            this.hamDetected = hamDetected;
            this.modelConfidenceAvg = modelConfidenceAvg;
        }

        public int getSpamDetected() {
            return spamDetected;
        }

        public void setSpamDetected(int spamDetected) {
            this.spamDetected = spamDetected;
        }

        public int getHamDetected() {
            return hamDetected;
        }

        public void setHamDetected(int hamDetected) {
            this.hamDetected = hamDetected;
        }

        public Map<String, Double> getModelConfidenceAvg() {
            return modelConfidenceAvg;
        }

        public void setModelConfidenceAvg(Map<String, Double> modelConfidenceAvg) {
            this.modelConfidenceAvg = modelConfidenceAvg;
        }

        @Override
        public String toString() {
            return "StatsDto{spam=" + spamDetected + ", ham=" + hamDetected + "}";
        }
    }

    @PostMapping("/sync-stats")
    public Map<String, Object> syncStats(@RequestBody StatsDto stats) {
        System.out.println("Received Sync: " + stats);

        // Aggregate (Simulated)
        globalStats.merge("spam_total", (long) stats.getSpamDetected(), (a, b) -> a + b);
        globalStats.merge("ham_total", (long) stats.getHamDetected(), (a, b) -> a + b);

        return Map.of(
                "status", "success",
                "global_spam", globalStats.getOrDefault("spam_total", 0L),
                "global_ham", globalStats.getOrDefault("ham_total", 0L));
    }
}
