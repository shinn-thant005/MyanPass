package com.myanpass.service;

import com.myanpass.dto.DashboardStatsDto;
import com.myanpass.dto.RegionHouseholdCountDto;
import com.myanpass.repository.HouseholdMemberRepository;
import com.myanpass.repository.HouseholdRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;

@Service
public class DashboardService {

    private record CanonicalRegion(String nameMm, String nameEn) {
    }

    /**
     * Canonical order of Myanmar's 15 administrative divisions (14 States/Regions +
     * Naypyitaw Union Territory), matching the exact Burmese spellings seeded in V7.
     */
    private static final List<CanonicalRegion> CANONICAL_REGIONS = List.of(
            new CanonicalRegion("နေပြည်တော်ပြည်ထောင်စုနယ်မြေ", "Naypyitaw Union Territory"),
            new CanonicalRegion("ရန်ကုန်တိုင်းဒေသကြီး", "Yangon Region"),
            new CanonicalRegion("မန္တလေးတိုင်းဒေသကြီး", "Mandalay Region"),
            new CanonicalRegion("ပဲခူးတိုင်းဒေသကြီး", "Bago Region"),
            new CanonicalRegion("စစ်ကိုင်းတိုင်းဒေသကြီး", "Sagaing Region"),
            new CanonicalRegion("ဧရာဝတီတိုင်းဒေသကြီး", "Ayeyarwady Region"),
            new CanonicalRegion("မကွေးတိုင်းဒေသကြီး", "Magway Region"),
            new CanonicalRegion("တနင်္သာရီတိုင်းဒေသကြီး", "Tanintharyi Region"),
            new CanonicalRegion("ရှမ်းပြည်နယ်", "Shan State"),
            new CanonicalRegion("မွန်ပြည်နယ်", "Mon State"),
            new CanonicalRegion("ကချင်ပြည်နယ်", "Kachin State"),
            new CanonicalRegion("ကယားပြည်နယ်", "Kayah State"),
            new CanonicalRegion("ကရင်ပြည်နယ်", "Kayin State"),
            new CanonicalRegion("ချင်းပြည်နယ်", "Chin State"),
            new CanonicalRegion("ရခိုင်ပြည်နယ်", "Rakhine State")
    );

    private static final Map<String, String> ALIAS_TO_MM = buildAliasMap();

    private final HouseholdRepository householdRepository;
    private final HouseholdMemberRepository memberRepository;

    public DashboardService(
            HouseholdRepository householdRepository,
            HouseholdMemberRepository memberRepository
    ) {
        this.householdRepository = householdRepository;
        this.memberRepository = memberRepository;
    }

    @Transactional(readOnly = true)
    public DashboardStatsDto getStats() {
        long totalHouseholds = householdRepository.count();
        long totalCitizens = memberRepository.count();

        Map<String, Long> countsByMm = new HashMap<>();
        for (CanonicalRegion region : CANONICAL_REGIONS) {
            countsByMm.put(region.nameMm(), 0L);
        }

        List<Object[]> rawRows = householdRepository.countHouseholdsByRegion();
        for (Object[] row : rawRows) {
            if (row == null || row.length < 2 || row[0] == null || row[1] == null) {
                continue;
            }
            String rawRegion = row[0].toString().trim();
            long count = ((Number) row[1]).longValue();
            String canonicalMm = resolveCanonicalMm(rawRegion);
            if (canonicalMm != null) {
                countsByMm.merge(canonicalMm, count, Long::sum);
            }
        }

        List<RegionHouseholdCountDto> regions = new ArrayList<>(CANONICAL_REGIONS.size());
        for (CanonicalRegion region : CANONICAL_REGIONS) {
            regions.add(new RegionHouseholdCountDto(
                    region.nameMm(),
                    region.nameEn(),
                    countsByMm.getOrDefault(region.nameMm(), 0L)
            ));
        }

        return new DashboardStatsDto(totalHouseholds, totalCitizens, regions);
    }

    private static String resolveCanonicalMm(String rawRegion) {
        if (rawRegion.isEmpty()) {
            return null;
        }
        String direct = ALIAS_TO_MM.get(rawRegion);
        if (direct != null) {
            return direct;
        }
        String lower = rawRegion.toLowerCase(Locale.ROOT);
        String byLower = ALIAS_TO_MM.get(lower);
        if (byLower != null) {
            return byLower;
        }
        // Fallback: match short English names (e.g. "Yangon" -> "Yangon Region").
        for (CanonicalRegion region : CANONICAL_REGIONS) {
            String firstWord = region.nameEn().split(" ", 2)[0].toLowerCase(Locale.ROOT);
            if (lower.equals(firstWord) || lower.contains(firstWord)) {
                return region.nameMm();
            }
        }
        return null;
    }

    private static Map<String, String> buildAliasMap() {
        Map<String, String> map = new HashMap<>();
        for (CanonicalRegion region : CANONICAL_REGIONS) {
            map.put(region.nameMm(), region.nameMm());
            map.put(region.nameEn().toLowerCase(Locale.ROOT), region.nameMm());
        }
        map.put("nay pyi taw", "နေပြည်တော်ပြည်ထောင်စုနယ်မြေ");
        map.put("naypyidaw", "နေပြည်တော်ပြည်ထောင်စုနယ်မြေ");
        map.put("naypyitaw", "နေပြည်တော်ပြည်ထောင်စုနယ်မြေ");
        map.put("karen state", "ကရင်ပြည်နယ်");
        map.put("karen", "ကရင်ပြည်နယ်");
        map.put("irrawaddy region", "ဧရာဝတီတိုင်းဒေသကြီး");
        map.put("arakan state", "ရခိုင်ပြည်နယ်");
        return map;
    }
}
