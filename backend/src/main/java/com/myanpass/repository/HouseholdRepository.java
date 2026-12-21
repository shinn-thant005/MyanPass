package com.myanpass.repository;

import com.myanpass.domain.Household;
import com.myanpass.dto.HouseholdSummaryDto;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.JpaSpecificationExecutor;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.Optional;

public interface HouseholdRepository extends JpaRepository<Household, Long>, JpaSpecificationExecutor<Household> {

    @Query("SELECT h FROM Household h WHERE LOWER(h.serialNumber) = LOWER(:serialNumber)")
    Optional<Household> findBySerialNumberIgnoreCase(@Param("serialNumber") String serialNumber);

    @Query("SELECT h.stateDivision, COUNT(h.id) FROM Household h GROUP BY h.stateDivision")
    List<Object[]> countHouseholdsByRegion();

    boolean existsBySerialNumberIgnoreCase(String serialNumber);

    boolean existsBySerialNumberIgnoreCaseAndIdNot(String serialNumber, Long id);

    @Query("""
            SELECT new com.myanpass.dto.HouseholdSummaryDto(
                h.id,
                h.serialNumber,
                h.ward,
                h.township,
                h.stateDivision,
                h.totalMaleReported,
                h.totalFemaleReported,
                COUNT(m.id)
            )
            FROM Household h
            LEFT JOIN HouseholdMember m ON m.household = h
            GROUP BY h.id, h.serialNumber, h.ward, h.township, h.stateDivision,
                     h.totalMaleReported, h.totalFemaleReported
            ORDER BY h.serialNumber ASC
            """)
    List<HouseholdSummaryDto> findAllSummaries();
}
