package com.myanpass.service;

import com.myanpass.domain.Household;
import com.myanpass.domain.HouseholdMember;
import com.myanpass.domain.HouseholdMembershipHistory;
import com.myanpass.domain.MaritalRelationshipHistory;
import com.myanpass.domain.MaritalStatus;
import com.myanpass.domain.MembershipStatus;
import com.myanpass.domain.RecordStatus;
import com.myanpass.domain.RelationType;
import com.myanpass.domain.ViewMode;
import com.myanpass.dto.AssignHouseholdRequestDto;
import com.myanpass.dto.CitizenHistoryDto;
import com.myanpass.dto.CreateMemberRequestDto;
import com.myanpass.dto.DivorceRequestDto;
import com.myanpass.dto.LinkRelationRequestDto;
import com.myanpass.dto.MemberLookupDto;
import com.myanpass.dto.MemberNodeDto;
import com.myanpass.dto.PageResponseDto;
import com.myanpass.dto.UpdateMemberRequestDto;
import com.myanpass.dto.VitalStatusRequestDto;
import com.myanpass.exception.InvalidQueryException;
import com.myanpass.exception.ResourceNotFoundException;
import com.myanpass.mapper.HouseholdGraphMapper;
import com.myanpass.repository.HouseholdMemberRepository;
import com.myanpass.repository.HouseholdMembershipHistoryRepository;
import com.myanpass.repository.HouseholdRepository;
import com.myanpass.repository.MaritalRelationshipHistoryRepository;
import com.myanpass.repository.spec.HouseholdMemberSpecifications;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Objects;

@Service
public class CitizenManagementService {

    private static final int DEFAULT_PAGE_SIZE = 20;
    private static final int MAX_PAGE_SIZE = 100;
    private static final Map<String, String> SORT_WHITELIST = Map.of(
            "fullNameEn", "fullNameEn",
            "nrcNumber", "nrcNumber",
            "dateOfBirth", "dateOfBirth",
            "occupation", "occupation",
            "currentCity", "currentCity",
            "recordStatus", "recordStatus",
            "createdAt", "createdAt",
            "updatedAt", "updatedAt"
    );

    private final HouseholdMemberRepository memberRepository;
    private final HouseholdRepository householdRepository;
    private final HouseholdMembershipHistoryRepository membershipHistoryRepository;
    private final MaritalRelationshipHistoryRepository maritalHistoryRepository;
    private final HouseholdGraphMapper mapper;
    private final AuditService auditService;

    public CitizenManagementService(
            HouseholdMemberRepository memberRepository,
            HouseholdRepository householdRepository,
            HouseholdMembershipHistoryRepository membershipHistoryRepository,
            MaritalRelationshipHistoryRepository maritalHistoryRepository,
            HouseholdGraphMapper mapper,
            AuditService auditService
    ) {
        this.memberRepository = memberRepository;
        this.householdRepository = householdRepository;
        this.membershipHistoryRepository = membershipHistoryRepository;
        this.maritalHistoryRepository = maritalHistoryRepository;
        this.mapper = mapper;
        this.auditService = auditService;
    }

    @Transactional(readOnly = true)
    public List<MemberLookupDto> lookup(String query) {
        String safeQuery = query == null ? "" : query.trim();
        return memberRepository.searchLookup(safeQuery, PageRequest.of(0, 20));
    }

    @Transactional(readOnly = true)
    public PageResponseDto<MemberNodeDto> listCitizenRecords(
            String query,
            String householdSerial,
            String region,
            String city,
            String township,
            MaritalStatus maritalStatus,
            MembershipStatus membershipStatus,
            RecordStatus recordStatus,
            Boolean hasNrc,
            String sex,
            String occupation,
            LocalDate dobFrom,
            LocalDate dobTo,
            Integer minAge,
            Integer maxAge,
            int page,
            int size,
            String sortBy,
            String sortDir
    ) {
        String safeSortField = SORT_WHITELIST.getOrDefault(
                sortBy == null ? "" : sortBy.trim(),
                "fullNameEn"
        );
        Sort.Direction direction = "desc".equalsIgnoreCase(sortDir) ? Sort.Direction.DESC : Sort.Direction.ASC;
        int safeSize = size <= 0 ? DEFAULT_PAGE_SIZE : Math.min(size, MAX_PAGE_SIZE);
        Pageable pageable = PageRequest.of(Math.max(0, page), safeSize, Sort.by(direction, safeSortField));

        Page<HouseholdMember> result = memberRepository.findAll(
                HouseholdMemberSpecifications.withFilters(
                        query, householdSerial, region, city, township,
                        maritalStatus, membershipStatus, recordStatus,
                        hasNrc, sex, occupation, dobFrom, dobTo, minAge, maxAge
                ),
                pageable
        );
        List<MemberNodeDto> content = result.getContent().stream()
                .map(m -> mapper.toNodeDto(m, 0, ViewMode.STANDARD))
                .toList();
        return PageResponseDto.from(result, content);
    }

    @Transactional
    public MemberNodeDto createMember(CreateMemberRequestDto req, String actor) {
        String nrc = normalizeIdentifier(req.nrcNumber());
        String uid = normalizeIdentifier(req.uidNumber());

        if (nrc != null && memberRepository.existsByNrcNumberIgnoreCase(nrc)) {
            throw new InvalidQueryException("A citizen with NRC '" + nrc + "' already exists.");
        }
        if (uid != null && memberRepository.existsByUidNumberIgnoreCase(uid)) {
            throw new InvalidQueryException("A citizen with UID '" + uid + "' already exists.");
        }

        Household household = null;
        int srNo = req.srNo() == null ? 1 : req.srNo();
        if (req.householdId() != null) {
            household = householdRepository.findById(req.householdId())
                    .orElseThrow(() -> new ResourceNotFoundException("No household found with id " + req.householdId() + "."));
            if (req.srNo() == null) {
                srNo = memberRepository.findMaxSrNoByHouseholdId(household.getId()) + 1;
            }
        }

        HouseholdMember member = new HouseholdMember();
        String rel = clean(req.relationshipToHead());
        member.assignHousehold(household, srNo, rel == null ? (household == null ? "Unassigned" : "Member") : rel);
        member.updateDetails(
                clean(req.fullNameMm()),
                req.fullNameEn().trim(),
                clean(req.aliases()),
                req.dobDay(),
                req.dobMonth(),
                req.dobYear(),
                req.dateOfBirth(),
                req.sex().trim().toUpperCase(Locale.ROOT),
                clean(req.fatherNameRaw()),
                clean(req.motherNameRaw()),
                rel,
                clean(req.occupation()),
                clean(req.nrcTownshipCode()),
                clean(req.nrcSymbol()),
                clean(req.nrcSerial()),
                nrc,
                clean(req.race()),
                clean(req.nationality()),
                clean(req.religion()),
                clean(req.remark()),
                uid,
                clean(req.currentCity()),
                clean(req.originCity()),
                req.recordStatus() == null ? RecordStatus.ACTIVE : req.recordStatus()
        );

        if (req.dateOfDeath() != null && req.dateOfBirth() != null && req.dateOfDeath().isBefore(req.dateOfBirth())) {
            throw new InvalidQueryException("dateOfDeath cannot be earlier than dateOfBirth.");
        }
        member.setDeathInfo(req.dateOfDeath(), clean(req.deathRemark()));

        // Apply optional initial parent links before persisting.
        if (req.fatherId() != null) {
            HouseholdMember father = requireMember(req.fatherId(), "fatherId");
            member.setFatherId(father.getId());
            if (member.getFatherNameRaw() == null) {
                member.setFatherNameRaw(father.getFullNameEn());
            }
        }
        if (req.motherId() != null) {
            HouseholdMember mother = requireMember(req.motherId(), "motherId");
            member.setMotherId(mother.getId());
            if (member.getMotherNameRaw() == null) {
                member.setMotherNameRaw(mother.getFullNameEn());
            }
        }

        HouseholdMember saved = memberRepository.save(member);

        if (household != null) {
            membershipHistoryRepository.save(new HouseholdMembershipHistory(
                    saved.getId(),
                    household,
                    saved.getRelationshipToHead(),
                    MembershipStatus.CURRENT,
                    LocalDate.now(),
                    "Initial assignment"
            ));
        }

        // Symmetric spouse link after ID exists.
        if (req.spouseId() != null) {
            applyLink(saved, requireMember(req.spouseId(), "spouseId"), RelationType.SPOUSE, actor);
        }

        auditService.record(actor, "CREATE_CITIZEN",
                "citizenId=" + saved.getId()
                        + ",hh=" + (household == null ? "unassigned" : household.getId())
                        + ",hasNrc=" + (nrc != null));

        return mapper.toNodeDto(saved, 0, ViewMode.STANDARD);
    }

    @Transactional
    public MemberNodeDto updateMember(Long memberId, UpdateMemberRequestDto req, String actor) {
        HouseholdMember member = requireMember(memberId, "id");

        String nrc = normalizeIdentifier(req.nrcNumber());
        String uid = normalizeIdentifier(req.uidNumber());

        if (nrc != null && memberRepository.existsByNrcNumberIgnoreCaseAndIdNot(nrc, memberId)) {
            throw new InvalidQueryException("NRC '" + nrc + "' is already assigned to another citizen.");
        }
        if (uid != null && memberRepository.existsByUidNumberIgnoreCaseAndIdNot(uid, memberId)) {
            throw new InvalidQueryException("UID '" + uid + "' is already assigned to another citizen.");
        }

        member.updateDetails(
                clean(req.fullNameMm()),
                req.fullNameEn().trim(),
                clean(req.aliases()),
                req.dobDay(),
                req.dobMonth(),
                req.dobYear(),
                req.dateOfBirth(),
                req.sex().trim().toUpperCase(Locale.ROOT),
                clean(req.fatherNameRaw()),
                clean(req.motherNameRaw()),
                clean(req.relationshipToHead()),
                clean(req.occupation()),
                clean(req.nrcTownshipCode()),
                clean(req.nrcSymbol()),
                clean(req.nrcSerial()),
                nrc,
                clean(req.race()),
                clean(req.nationality()),
                clean(req.religion()),
                clean(req.remark()),
                uid,
                clean(req.currentCity()),
                clean(req.originCity()),
                req.recordStatus()
        );

        if (req.dateOfDeath() != null) {
            LocalDate dob = req.dateOfBirth() != null ? req.dateOfBirth() : member.getDateOfBirth();
            if (dob != null && req.dateOfDeath().isBefore(dob)) {
                throw new InvalidQueryException("dateOfDeath cannot be earlier than dateOfBirth.");
            }
        }
        if (req.recordStatus() == RecordStatus.DECEASED) {
            member.setDeathInfo(
                    req.dateOfDeath() != null ? req.dateOfDeath() : member.getDateOfDeath(),
                    req.deathRemark() != null ? clean(req.deathRemark()) : member.getDeathRemark()
            );
        } else if (req.recordStatus() == RecordStatus.ACTIVE && req.dateOfDeath() == null) {
            member.setDeathInfo(null, req.deathRemark() == null ? null : clean(req.deathRemark()));
        } else if (req.dateOfDeath() != null || req.deathRemark() != null) {
            member.setDeathInfo(req.dateOfDeath(), clean(req.deathRemark()));
        }

        HouseholdMember saved = memberRepository.save(member);
        auditService.record(actor, "UPDATE_CITIZEN", "citizenId=" + saved.getId());
        return mapper.toNodeDto(saved, 0, ViewMode.STANDARD);
    }

    @Transactional
    public MemberNodeDto updateVitalStatus(Long memberId, VitalStatusRequestDto req, String actor) {
        HouseholdMember member = requireMember(memberId, "id");
        boolean markDeceased = Boolean.TRUE.equals(req.isDeceased());
        LocalDate effectiveDod = markDeceased
                ? (req.dateOfDeath() != null ? req.dateOfDeath() : member.getDateOfDeath())
                : null;
        if (markDeceased && effectiveDod != null && member.getDateOfBirth() != null
                && effectiveDod.isBefore(member.getDateOfBirth())) {
            throw new InvalidQueryException("dateOfDeath cannot be earlier than dateOfBirth.");
        }

        boolean clearDod = !markDeceased && Boolean.TRUE.equals(req.clearDateOfDeath());
        member.updateVitalStatus(markDeceased, effectiveDod, clean(req.deathRemark()), clearDod);
        HouseholdMember saved = memberRepository.save(member);

        String action = markDeceased ? "MARK_DECEASED" : "MARK_ALIVE";
        String targetRef = "citizenId=" + saved.getId()
                + (markDeceased && effectiveDod != null ? ",dod=" + effectiveDod : "");
        auditService.record(actor, action, targetRef);

        return mapper.toNodeDto(saved, 0, ViewMode.STANDARD);
    }

    @Transactional
    public MemberNodeDto linkRelation(LinkRelationRequestDto req, String actor) {
        if (Objects.equals(req.sourceMemberId(), req.targetMemberId())) {
            throw new InvalidQueryException("A citizen cannot be linked to themselves.");
        }

        HouseholdMember source = requireMember(req.sourceMemberId(), "sourceMemberId");
        HouseholdMember target = requireMember(req.targetMemberId(), "targetMemberId");

        applyLink(source, target, req.relationType(), actor);
        return mapper.toNodeDto(target, 0, ViewMode.STANDARD);
    }

    @Transactional
    public MemberNodeDto unlinkRelation(Long memberId, RelationType relationType, String actor) {
        if (relationType == null) {
            throw new InvalidQueryException("relationType query parameter is required (FATHER, MOTHER, or SPOUSE).");
        }
        HouseholdMember member = requireMember(memberId, "id");

        switch (relationType) {
            case FATHER -> member.setFatherId(null);
            case MOTHER -> member.setMotherId(null);
            case SPOUSE -> {
                Long formerSpouseId = member.getSpouseId();
                member.setSpouseId(null);
                if (formerSpouseId != null) {
                    long a = Math.min(member.getId(), formerSpouseId);
                    long b = Math.max(member.getId(), formerSpouseId);
                    maritalHistoryRepository.findByPairAndStatus(a, b, MaritalStatus.CURRENT)
                            .ifPresent(maritalHistoryRepository::delete);

                    memberRepository.findByIdWithHousehold(formerSpouseId).ifPresent(spouse -> {
                        if (Objects.equals(spouse.getSpouseId(), member.getId())) {
                            spouse.setSpouseId(null);
                            memberRepository.save(spouse);
                        }
                    });
                }
            }
        }

        HouseholdMember saved = memberRepository.save(member);
        auditService.record(actor, "UNLINK_RELATION",
                "citizenId=" + saved.getId() + ",type=" + relationType.name());
        return mapper.toNodeDto(saved, 0, ViewMode.STANDARD);
    }

    @Transactional
    public MemberNodeDto divorce(Long memberId, DivorceRequestDto req, String actor) {
        HouseholdMember member = requireMember(memberId, "id");
        Long spouseId = member.getSpouseId();
        if (spouseId == null) {
            throw new InvalidQueryException("This citizen does not have a currently linked spouse to mark as divorced.");
        }

        HouseholdMember spouse = requireMember(spouseId, "spouseId");
        LocalDate endDate = (req != null && req.endDate() != null) ? req.endDate() : LocalDate.now();
        String reason = (req != null) ? clean(req.reason()) : null;

        // Clear current spouse pointers symmetrically while preserving ALL children's father_id/mother_id links.
        member.setSpouseId(null);
        if (Objects.equals(spouse.getSpouseId(), member.getId())) {
            spouse.setSpouseId(null);
        }
        memberRepository.save(member);
        memberRepository.save(spouse);

        long a = Math.min(member.getId(), spouse.getId());
        long b = Math.max(member.getId(), spouse.getId());
        MaritalRelationshipHistory history = maritalHistoryRepository
                .findByPairAndStatus(a, b, MaritalStatus.CURRENT)
                .orElseGet(() -> new MaritalRelationshipHistory(a, b, MaritalStatus.CURRENT, null, null, null));
        history.markEnded(MaritalStatus.DIVORCED, endDate, reason == null ? "Divorced" : reason);
        maritalHistoryRepository.save(history);

        auditService.record(actor, "DIVORCE_SPOUSE",
                "memberA=" + a + ",memberB=" + b + ",endDate=" + endDate);

        return mapper.toNodeDto(member, 0, ViewMode.STANDARD);
    }

    @Transactional(readOnly = true)
    public CitizenHistoryDto getHistory(Long memberId) {
        requireMember(memberId, "id");

        List<HouseholdMembershipHistory> prevHouseholds = membershipHistoryRepository.findPreviousByMemberId(memberId);
        List<CitizenHistoryDto.PreviousHouseholdItem> prevHhItems = prevHouseholds.stream()
                .map(h -> new CitizenHistoryDto.PreviousHouseholdItem(
                        h.getHousehold().getId(),
                        h.getHousehold().getSerialNumber(),
                        h.getHousehold().getTownship(),
                        h.getHousehold().getStateDivision(),
                        h.getRelationshipToHead(),
                        h.getStartDate(),
                        h.getEndDate(),
                        h.getReason()
                ))
                .toList();

        List<MaritalRelationshipHistory> formerMarriages = maritalHistoryRepository.findFormerByMemberId(memberId);
        List<Long> otherIds = formerMarriages.stream().map(r -> r.otherMemberId(memberId)).distinct().toList();
        Map<Long, HouseholdMember> othersById = new HashMap<>();
        if (!otherIds.isEmpty()) {
            for (HouseholdMember m : memberRepository.findAllByIdInWithHousehold(otherIds)) {
                othersById.put(m.getId(), m);
            }
        }

        List<CitizenHistoryDto.FormerSpouseItem> formerSpouseItems = new ArrayList<>();
        for (MaritalRelationshipHistory rel : formerMarriages) {
            Long otherId = rel.otherMemberId(memberId);
            HouseholdMember other = othersById.get(otherId);
            formerSpouseItems.add(new CitizenHistoryDto.FormerSpouseItem(
                    otherId,
                    other == null ? "Citizen #" + otherId : other.getFullNameEn(),
                    other == null ? null : other.getFullNameMm(),
                    other == null ? null : other.getNrcNumber(),
                    rel.getStatus().name(),
                    rel.getStartDate(),
                    rel.getEndDate(),
                    rel.getNote()
            ));
        }

        return new CitizenHistoryDto(memberId, prevHhItems, formerSpouseItems);
    }

    @Transactional
    public MemberNodeDto moveHousehold(Long memberId, AssignHouseholdRequestDto req, String actor) {
        HouseholdMember member = requireMember(memberId, "id");
        Household targetHousehold = householdRepository.findById(req.targetHouseholdId())
                .orElseThrow(() -> new ResourceNotFoundException(
                        "No household found with id " + req.targetHouseholdId() + "."));

        Long previousHhId = member.getHousehold() == null ? null : member.getHousehold().getId();
        boolean changingHousehold = !Objects.equals(previousHhId, targetHousehold.getId());
        int srNo = changingHousehold
                ? memberRepository.findMaxSrNoByHouseholdId(targetHousehold.getId()) + 1
                : member.getSrNo();

        String relationship = clean(req.relationshipToHead());
        if (relationship == null) {
            relationship = member.getRelationshipToHead();
        }
        if (relationship == null || relationship.isBlank() || "Unassigned".equalsIgnoreCase(relationship)) {
            relationship = "Member";
        }

        String reason = clean(req.reason());
        if (changingHousehold) {
            LocalDate today = LocalDate.now();
            membershipHistoryRepository.findByMemberIdAndStatus(member.getId(), MembershipStatus.CURRENT)
                    .ifPresent(current -> {
                        current.markPrevious(today, reason == null ? "Transferred" : reason);
                        membershipHistoryRepository.saveAndFlush(current);
                    });
            membershipHistoryRepository.save(new HouseholdMembershipHistory(
                    member.getId(),
                    targetHousehold,
                    relationship,
                    MembershipStatus.CURRENT,
                    today,
                    reason
            ));
        }

        member.assignHousehold(targetHousehold, srNo, relationship);
        String nextCity = firstNonBlank(targetHousehold.getTown(), targetHousehold.getTownship());
        if (nextCity != null) {
            member.setCurrentCity(nextCity);
        }

        HouseholdMember saved = memberRepository.save(member);
        auditService.record(actor, "MOVE_HOUSEHOLD",
                "citizenId=" + saved.getId()
                        + ",fromHh=" + (previousHhId == null ? "none" : previousHhId)
                        + ",toHh=" + targetHousehold.getId()
                        + (reason == null ? "" : ",reason=" + reason));

        return mapper.toNodeDto(saved, 0, ViewMode.STANDARD);
    }

    private void applyLink(HouseholdMember source, HouseholdMember target, RelationType type, String actor) {
        switch (type) {
            case FATHER -> {
                if (target.getFatherId() != null) {
                    if (Objects.equals(target.getFatherId(), source.getId())) {
                        throw new InvalidQueryException("This father link already exists.");
                    }
                    throw new InvalidQueryException(
                            "Target citizen already has a different father linked. Unlink first before reassigning.");
                }
                target.setFatherId(source.getId());
                if (target.getFatherNameRaw() == null || target.getFatherNameRaw().isBlank()) {
                    target.setFatherNameRaw(source.getFullNameEn());
                }
                memberRepository.save(target);
            }
            case MOTHER -> {
                if (target.getMotherId() != null) {
                    if (Objects.equals(target.getMotherId(), source.getId())) {
                        throw new InvalidQueryException("This mother link already exists.");
                    }
                    throw new InvalidQueryException(
                            "Target citizen already has a different mother linked. Unlink first before reassigning.");
                }
                target.setMotherId(source.getId());
                if (target.getMotherNameRaw() == null || target.getMotherNameRaw().isBlank()) {
                    target.setMotherNameRaw(source.getFullNameEn());
                }
                memberRepository.save(target);
            }
            case SPOUSE -> {
                if (Objects.equals(source.getSpouseId(), target.getId())
                        && Objects.equals(target.getSpouseId(), source.getId())) {
                    throw new InvalidQueryException("These citizens are already linked as spouses.");
                }
                if (source.getSpouseId() != null && !Objects.equals(source.getSpouseId(), target.getId())) {
                    throw new InvalidQueryException(
                            source.getFullNameEn() + " already has a linked spouse. Unlink first before reassigning.");
                }
                if (target.getSpouseId() != null && !Objects.equals(target.getSpouseId(), source.getId())) {
                    throw new InvalidQueryException(
                            target.getFullNameEn() + " already has a linked spouse. Unlink first before reassigning.");
                }
                source.setSpouseId(target.getId());
                target.setSpouseId(source.getId());
                memberRepository.save(source);
                memberRepository.save(target);

                long a = Math.min(source.getId(), target.getId());
                long b = Math.max(source.getId(), target.getId());
                if (maritalHistoryRepository.findByPairAndStatus(a, b, MaritalStatus.CURRENT).isEmpty()) {
                    maritalHistoryRepository.save(new MaritalRelationshipHistory(
                            a, b, MaritalStatus.CURRENT, LocalDate.now(), null, "Linked"
                    ));
                }
            }
        }

        auditService.record(actor, "LINK_RELATION",
                "src=" + source.getId() + ",dst=" + target.getId() + ",type=" + type.name());
    }

    private HouseholdMember requireMember(Long id, String field) {
        return memberRepository.findByIdWithHousehold(id)
                .orElseThrow(() -> new ResourceNotFoundException("No citizen found for " + field + "=" + id + "."));
    }

    private String clean(String value) {
        return (value != null && !value.isBlank()) ? value.trim() : null;
    }

    private String normalizeIdentifier(String value) {
        String cleaned = clean(value);
        return cleaned == null ? null : cleaned.replaceAll("\\s+", "");
    }

    private String firstNonBlank(String a, String b) {
        if (a != null && !a.isBlank()) {
            return a.trim();
        }
        if (b != null && !b.isBlank()) {
            return b.trim();
        }
        return null;
    }
}
