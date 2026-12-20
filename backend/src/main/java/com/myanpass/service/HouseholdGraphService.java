package com.myanpass.service;

import com.myanpass.ai.IdentifierNormalizer;
import com.myanpass.domain.EdgeType;
import com.myanpass.domain.Household;
import com.myanpass.domain.HouseholdMember;
import com.myanpass.domain.HouseholdMembershipHistory;
import com.myanpass.domain.MaritalRelationshipHistory;
import com.myanpass.domain.RelationDirection;
import com.myanpass.domain.ViewMode;
import com.myanpass.dto.GraphEdgeDto;
import com.myanpass.dto.GraphResponseDto;
import com.myanpass.dto.HouseholdSummaryDto;
import com.myanpass.dto.MemberNodeDto;
import com.myanpass.exception.InvalidQueryException;
import com.myanpass.exception.ResourceNotFoundException;
import com.myanpass.mapper.HouseholdGraphMapper;
import com.myanpass.repository.HouseholdGraphQueryRepository;
import com.myanpass.repository.HouseholdMemberRepository;
import com.myanpass.repository.HouseholdMembershipHistoryRepository;
import com.myanpass.repository.HouseholdRepository;
import com.myanpass.repository.MaritalRelationshipHistoryRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;

@Service
public class HouseholdGraphService {

    private final HouseholdRepository householdRepository;
    private final HouseholdMemberRepository memberRepository;
    private final HouseholdGraphQueryRepository graphQueryRepository;
    private final HouseholdMembershipHistoryRepository membershipHistoryRepository;
    private final MaritalRelationshipHistoryRepository maritalHistoryRepository;
    private final HouseholdGraphMapper mapper;
    private final AuditService auditService;

    public HouseholdGraphService(
            HouseholdRepository householdRepository,
            HouseholdMemberRepository memberRepository,
            HouseholdGraphQueryRepository graphQueryRepository,
            HouseholdMembershipHistoryRepository membershipHistoryRepository,
            MaritalRelationshipHistoryRepository maritalHistoryRepository,
            HouseholdGraphMapper mapper,
            AuditService auditService
    ) {
        this.householdRepository = householdRepository;
        this.memberRepository = memberRepository;
        this.graphQueryRepository = graphQueryRepository;
        this.membershipHistoryRepository = membershipHistoryRepository;
        this.maritalHistoryRepository = maritalHistoryRepository;
        this.mapper = mapper;
        this.auditService = auditService;
    }

    @Transactional(readOnly = true)
    public List<HouseholdSummaryDto> listHouseholds() {
        return householdRepository.findAllSummaries();
    }

    @Transactional
    public GraphResponseDto getHouseholdTree(
            String nrc,
            String uid,
            String serialNumber,
            int degree,
            ViewMode viewMode,
            String actor,
            boolean writeAudit
    ) {
        return getHouseholdTree(nrc, uid, serialNumber, degree, viewMode, false, actor, writeAudit);
    }

    @Transactional
    public GraphResponseDto getHouseholdTree(
            String nrc,
            String uid,
            String serialNumber,
            int degree,
            ViewMode viewMode,
            boolean includeHistory,
            String actor,
            boolean writeAudit
    ) {
        return getHouseholdTree(nrc, uid, serialNumber, degree, viewMode, includeHistory, actor, writeAudit, null);
    }

    @Transactional
    public GraphResponseDto getHouseholdTree(
            String nrc,
            String uid,
            String serialNumber,
            int degree,
            ViewMode viewMode,
            boolean includeHistory,
            String actor,
            boolean writeAudit,
            List<String> displayFields
    ) {
        if (degree < 0 || degree > 3) {
            throw new InvalidQueryException("degree must be between 0 and 3.");
        }
        ViewMode effectiveMode = viewMode == null ? ViewMode.STANDARD : viewMode;
        String cleanNrc = clean(nrc);
        String cleanUid = clean(uid);
        String cleanSerial = clean(serialNumber);

        if (cleanNrc == null && cleanUid == null && cleanSerial == null) {
            throw new InvalidQueryException("Provide at least one identifier: nrc, uid, or serialNumber.");
        }

        String rootRef;
        Map<Long, Integer> memberDepths;

        if (cleanNrc != null) {
            HouseholdMember seed = memberRepository.findByNrcNumberIgnoreCase(cleanNrc)
                    .orElseThrow(() -> new ResourceNotFoundException("No citizen found with NRC '" + cleanNrc + "'."));
            rootRef = "nrc=" + seed.getNrcNumber();
            memberDepths = graphQueryRepository.traverseFromMember(seed.getId(), degree);
        } else if (cleanUid != null) {
            HouseholdMember seed = memberRepository.findByUidNumberIgnoreCase(cleanUid)
                    .orElseThrow(() -> new ResourceNotFoundException("No citizen found with UID '" + cleanUid + "'."));
            rootRef = "uid=" + seed.getUidNumber();
            memberDepths = graphQueryRepository.traverseFromMember(seed.getId(), degree);
        } else {
            Household seed = findHouseholdBySerialFlexible(cleanSerial)
                    .orElseThrow(() -> new ResourceNotFoundException("No household found with serialNumber '" + cleanSerial + "'."));
            rootRef = "serial=" + seed.getSerialNumber();
            memberDepths = graphQueryRepository.traverseFromHousehold(seed.getId(), degree);
        }

        if (memberDepths.isEmpty()) {
            throw new ResourceNotFoundException("No linked household members found for " + rootRef + ".");
        }

        List<HouseholdMember> members = memberRepository.findAllByIdInWithHousehold(memberDepths.keySet());
        members.sort(Comparator
                .comparingInt((HouseholdMember m) -> memberDepths.getOrDefault(m.getId(), Integer.MAX_VALUE))
                .thenComparing(m -> (m.getHousehold() == null || m.getHousehold().getSerialNumber() == null)
                        ? "" : m.getHousehold().getSerialNumber())
                .thenComparingInt(HouseholdMember::getSrNo));

        Map<Long, HouseholdMember> memberById = new HashMap<>();
        Set<Long> householdIds = new HashSet<>();
        List<MemberNodeDto> nodes = new ArrayList<>(members.size());
        for (HouseholdMember m : members) {
            memberById.put(m.getId(), m);
            if (m.getHousehold() != null) {
                householdIds.add(m.getHousehold().getId());
            }
            nodes.add(mapper.toNodeDto(m, memberDepths.getOrDefault(m.getId(), 0), effectiveMode, displayFields));
        }

        List<GraphEdgeDto> edges = buildEdges(members, memberById);
        if (includeHistory) {
            appendHistory(members, memberById, nodes, edges, householdIds, effectiveMode, displayFields);
        }

        if (writeAudit) {
            // Log masked/non-PII reference where possible
            String auditRef = redactTargetRef(cleanNrc, cleanUid, cleanSerial)
                    + ",degree=" + degree + ",view=" + effectiveMode.name()
                    + (includeHistory ? ",history=true" : "");
            auditService.record(actor, "GRAPH_TREE_QUERY", auditRef);
        }

        return new GraphResponseDto(rootRef, effectiveMode, degree, householdIds.size(), nodes, edges);
    }

    @Transactional
    public GraphResponseDto getCitizenRelations(
            Long citizenId,
            RelationDirection direction,
            ViewMode viewMode,
            String actor
    ) {
        return getCitizenRelations(citizenId, direction, viewMode, false, actor);
    }

    /**
     * Directional 1-hop relation fetch for interactive draw.io-style branching on the canvas.
     * UP    = parents (father, mother)
     * DOWN  = children
     * LEFT  = spouse & siblings
     * RIGHT = same-household peers & cross-household transfer candidates
     * ALL   = union of all four directions
     */
    @Transactional
    public GraphResponseDto getCitizenRelations(
            Long citizenId,
            RelationDirection direction,
            ViewMode viewMode,
            boolean includeHistory,
            String actor
    ) {
        RelationDirection effectiveDir = direction == null ? RelationDirection.ALL : direction;
        ViewMode effectiveMode = viewMode == null ? ViewMode.STANDARD : viewMode;

        HouseholdMember anchor = memberRepository.findByIdWithHousehold(citizenId)
                .orElseThrow(() -> new ResourceNotFoundException("No citizen found with id " + citizenId + "."));

        Map<Long, HouseholdMember> collected = new HashMap<>();
        collected.put(anchor.getId(), anchor);

        if (effectiveDir == RelationDirection.UP || effectiveDir == RelationDirection.ALL) {
            List<Long> parentIds = new ArrayList<>();
            if (anchor.getFatherId() != null) {
                parentIds.add(anchor.getFatherId());
            }
            if (anchor.getMotherId() != null) {
                parentIds.add(anchor.getMotherId());
            }
            if (!parentIds.isEmpty()) {
                for (HouseholdMember parent : memberRepository.findAllByIdInWithHousehold(parentIds)) {
                    collected.put(parent.getId(), parent);
                }
            }
        }

        if (effectiveDir == RelationDirection.DOWN || effectiveDir == RelationDirection.ALL) {
            for (HouseholdMember child : memberRepository.findChildrenByParentId(anchor.getId())) {
                collected.put(child.getId(), child);
            }
        }

        if (effectiveDir == RelationDirection.LEFT || effectiveDir == RelationDirection.ALL) {
            if (anchor.getSpouseId() != null) {
                memberRepository.findByIdWithHousehold(anchor.getSpouseId())
                        .ifPresent(spouse -> collected.put(spouse.getId(), spouse));
            }
            for (HouseholdMember backSpouse : memberRepository.findSpouseBacklinks(anchor.getId())) {
                collected.put(backSpouse.getId(), backSpouse);
            }
            if (anchor.getFatherId() != null || anchor.getMotherId() != null) {
                for (HouseholdMember sibling : memberRepository.findSiblings(
                        anchor.getId(), anchor.getFatherId(), anchor.getMotherId())) {
                    collected.put(sibling.getId(), sibling);
                }
            }
        }

        if (effectiveDir == RelationDirection.RIGHT || effectiveDir == RelationDirection.ALL) {
            if (anchor.getHousehold() != null) {
                for (HouseholdMember peer : memberRepository.findHouseholdPeers(
                        anchor.getHousehold().getId(), anchor.getId())) {
                    collected.put(peer.getId(), peer);
                }
            }
            if (anchor.getDateOfBirth() != null && (anchor.getFatherId() != null || anchor.getMotherId() != null)) {
                Long anchorHhId = anchor.getHousehold() == null ? null : anchor.getHousehold().getId();
                for (HouseholdMember candidate : memberRepository.findTransferCandidates(
                        anchor.getId(),
                        anchorHhId,
                        anchor.getSex(),
                        anchor.getDateOfBirth(),
                        anchor.getFatherId(),
                        anchor.getMotherId())) {
                    collected.put(candidate.getId(), candidate);
                }
            }
        }

        List<HouseholdMember> members = new ArrayList<>(collected.values());
        members.sort(Comparator
                .comparingInt((HouseholdMember m) -> Objects.equals(m.getId(), anchor.getId()) ? 0 : 1)
                .thenComparing(m -> (m.getHousehold() == null || m.getHousehold().getSerialNumber() == null)
                        ? "" : m.getHousehold().getSerialNumber())
                .thenComparingInt(HouseholdMember::getSrNo));

        Set<Long> householdIds = new HashSet<>();
        List<MemberNodeDto> nodes = new ArrayList<>(members.size());
        for (HouseholdMember m : members) {
            if (m.getHousehold() != null) {
                householdIds.add(m.getHousehold().getId());
            }
            int depth = Objects.equals(m.getId(), anchor.getId()) ? 0 : 1;
            nodes.add(mapper.toNodeDto(m, depth, effectiveMode));
        }

        List<GraphEdgeDto> edges = buildEdges(members, collected);
        if (includeHistory) {
            appendHistory(members, collected, nodes, edges, householdIds, effectiveMode, null);
        }
        String rootRef = "citizen=" + anchor.getId() + ",dir=" + effectiveDir.name();
        auditService.record(actor, "CITIZEN_RELATIONS_QUERY",
                "citizenId=" + anchor.getId() + ",dir=" + effectiveDir.name()
                        + ",view=" + effectiveMode.name() + (includeHistory ? ",history=true" : ""));

        return new GraphResponseDto(rootRef, effectiveMode, 1, householdIds.size(), nodes, edges);
    }

    private void appendHistory(
            List<HouseholdMember> members,
            Map<Long, HouseholdMember> memberById,
            List<MemberNodeDto> nodes,
            List<GraphEdgeDto> edges,
            Set<Long> householdIds,
            ViewMode viewMode,
            List<String> displayFields
    ) {
        if (members.isEmpty()) {
            return;
        }
        Set<Long> memberIds = memberById.keySet();
        Set<String> emittedKeys = new HashSet<>();
        for (GraphEdgeDto e : edges) {
            emittedKeys.add(e.sourceId() + "->" + e.targetId() + ":" + e.edgeType().name());
        }

        // 1. Former spouse relationships (pull ex-spouse node into result if not yet present).
        List<MaritalRelationshipHistory> formerMarriages = maritalHistoryRepository.findFormerByMemberIds(memberIds);
        Set<Long> missingSpouseIds = new LinkedHashSet<>();
        for (MaritalRelationshipHistory rel : formerMarriages) {
            if (!memberById.containsKey(rel.getMemberAId())) {
                missingSpouseIds.add(rel.getMemberAId());
            }
            if (!memberById.containsKey(rel.getMemberBId())) {
                missingSpouseIds.add(rel.getMemberBId());
            }
        }
        if (!missingSpouseIds.isEmpty()) {
            for (HouseholdMember ex : memberRepository.findAllByIdInWithHousehold(missingSpouseIds)) {
                memberById.put(ex.getId(), ex);
                if (ex.getHousehold() != null) {
                    householdIds.add(ex.getHousehold().getId());
                }
                nodes.add(mapper.toNodeDto(ex, 1, viewMode, displayFields));
            }
        }
        for (MaritalRelationshipHistory rel : formerMarriages) {
            HouseholdMember a = memberById.get(rel.getMemberAId());
            HouseholdMember b = memberById.get(rel.getMemberBId());
            if (a == null || b == null) {
                continue;
            }
            Long hhA = a.getHousehold() == null ? null : a.getHousehold().getId();
            Long hhB = b.getHousehold() == null ? null : b.getHousehold().getId();
            boolean cross = !Objects.equals(hhA, hhB);
            String label = rel.getStatus().name().equals("WIDOWED") ? "Widowed" : "Divorced";
            String key = rel.getMemberAId() + "->" + rel.getMemberBId() + ":" + EdgeType.FORMER_SPOUSE_OF.name();
            if (emittedKeys.add(key)) {
                edges.add(new GraphEdgeDto(
                        rel.getMemberAId(),
                        rel.getMemberBId(),
                        EdgeType.FORMER_SPOUSE_OF,
                        label,
                        cross,
                        rel.getStatus().name(),
                        rel.getEndDate(),
                        rel.getNote()
                ));
            }
        }

        // 2. Previous household links (targetId holds the former householdId).
        List<HouseholdMembershipHistory> prevHouseholds = membershipHistoryRepository.findPreviousByMemberIds(memberIds);
        for (HouseholdMembershipHistory prev : prevHouseholds) {
            Long hhId = prev.getHousehold().getId();
            String key = prev.getMemberId() + "->" + hhId + ":" + EdgeType.PREVIOUS_HOUSEHOLD_LINK.name();
            if (emittedKeys.add(key)) {
                String serial = prev.getHousehold().getSerialNumber();
                String label = serial == null ? "Prev. HH" : "Prev. " + serial;
                edges.add(new GraphEdgeDto(
                        prev.getMemberId(),
                        hhId,
                        EdgeType.PREVIOUS_HOUSEHOLD_LINK,
                        label,
                        true,
                        prev.getStatus().name(),
                        prev.getEndDate(),
                        prev.getReason()
                ));
            }
        }
    }

    private List<GraphEdgeDto> buildEdges(List<HouseholdMember> members, Map<Long, HouseholdMember> memberById) {
        Set<String> emittedKeys = new HashSet<>();
        Set<Long> kinshipConnectedIds = new HashSet<>();
        List<GraphEdgeDto> edges = new ArrayList<>();

        for (HouseholdMember member : members) {
            Long childId = member.getId();
            Long childHhId = member.getHousehold() == null ? null : member.getHousehold().getId();

            if (member.getFatherId() != null && memberById.containsKey(member.getFatherId())) {
                HouseholdMember father = memberById.get(member.getFatherId());
                Long fatherHhId = father.getHousehold() == null ? null : father.getHousehold().getId();
                boolean crossHh = !Objects.equals(fatherHhId, childHhId);
                addEdge(edges, emittedKeys, father.getId(), childId, EdgeType.FATHER_OF, "Father", crossHh);
                kinshipConnectedIds.add(father.getId());
                kinshipConnectedIds.add(childId);
                if (crossHh) {
                    addEdge(edges, emittedKeys, father.getId(), childId, EdgeType.CROSS_HOUSEHOLD_LINK,
                            "Cross-Household", true);
                }
            }

            if (member.getMotherId() != null && memberById.containsKey(member.getMotherId())) {
                HouseholdMember mother = memberById.get(member.getMotherId());
                Long motherHhId = mother.getHousehold() == null ? null : mother.getHousehold().getId();
                boolean crossHh = !Objects.equals(motherHhId, childHhId);
                addEdge(edges, emittedKeys, mother.getId(), childId, EdgeType.MOTHER_OF, "Mother", crossHh);
                kinshipConnectedIds.add(mother.getId());
                kinshipConnectedIds.add(childId);
                if (crossHh) {
                    addEdge(edges, emittedKeys, mother.getId(), childId, EdgeType.CROSS_HOUSEHOLD_LINK,
                            "Cross-Household", true);
                }
            }

            if (member.getSpouseId() != null && memberById.containsKey(member.getSpouseId())) {
                HouseholdMember spouse = memberById.get(member.getSpouseId());
                Long spouseHhId = spouse.getHousehold() == null ? null : spouse.getHousehold().getId();
                long a = Math.min(childId, spouse.getId());
                long b = Math.max(childId, spouse.getId());
                boolean crossHh = !Objects.equals(spouseHhId, childHhId);
                addEdge(edges, emittedKeys, a, b, EdgeType.SPOUSE_OF, "Spouse", crossHh);
                kinshipConnectedIds.add(a);
                kinshipConnectedIds.add(b);
                if (crossHh) {
                    addEdge(edges, emittedKeys, a, b, EdgeType.CROSS_HOUSEHOLD_LINK, "Cross-Household", true);
                }
            }
        }

        // Group same-household members so any member without a direct kinship link stays visibly attached to head.
        Map<Long, List<HouseholdMember>> byHousehold = new HashMap<>();
        for (HouseholdMember m : members) {
            if (m.getHousehold() != null) {
                byHousehold.computeIfAbsent(m.getHousehold().getId(), k -> new ArrayList<>()).add(m);
            }
        }
        for (List<HouseholdMember> hhMembers : byHousehold.values()) {
            if (hhMembers.size() < 2) {
                continue;
            }
            HouseholdMember anchor = hhMembers.stream()
                    .filter(m -> isHeadRole(m.getRelationshipToHead()))
                    .findFirst()
                    .orElse(hhMembers.get(0));
            for (HouseholdMember m : hhMembers) {
                if (Objects.equals(m.getId(), anchor.getId())) {
                    continue;
                }
                if (!kinshipConnectedIds.contains(m.getId())) {
                    addEdge(edges, emittedKeys, anchor.getId(), m.getId(), EdgeType.SAME_HOUSEHOLD, "Same Household", false);
                }
            }
        }

        // Emit cross-household transfer candidate edges when two distinct households share identical parent + DOB + sex.
        Set<Long> matchedPairNodes = new LinkedHashSet<>();
        for (int i = 0; i < members.size(); i++) {
            HouseholdMember a = members.get(i);
            for (int j = i + 1; j < members.size(); j++) {
                HouseholdMember b = members.get(j);
                Long hhA = a.getHousehold() == null ? null : a.getHousehold().getId();
                Long hhB = b.getHousehold() == null ? null : b.getHousehold().getId();
                if (Objects.equals(hhA, hhB)) {
                    continue;
                }
                if (!Objects.equals(a.getSex(), b.getSex())) {
                    continue;
                }
                if (a.getDateOfBirth() == null || !a.getDateOfBirth().equals(b.getDateOfBirth())) {
                    continue;
                }
                boolean sharedParent = (a.getFatherId() != null && a.getFatherId().equals(b.getFatherId()))
                        || (a.getMotherId() != null && a.getMotherId().equals(b.getMotherId()));
                if (sharedParent) {
                    long minId = Math.min(a.getId(), b.getId());
                    long maxId = Math.max(a.getId(), b.getId());
                    addEdge(edges, emittedKeys, minId, maxId, EdgeType.CROSS_HOUSEHOLD_LINK, "Transfer Match?", true);
                    matchedPairNodes.add(minId);
                    matchedPairNodes.add(maxId);
                }
            }
        }

        return edges;
    }

    private void addEdge(
            List<GraphEdgeDto> edges,
            Set<String> emittedKeys,
            Long sourceId,
            Long targetId,
            EdgeType edgeType,
            String label,
            boolean crossHousehold
    ) {
        String key = sourceId + "->" + targetId + ":" + edgeType.name();
        if (emittedKeys.add(key)) {
            edges.add(new GraphEdgeDto(sourceId, targetId, edgeType, label, crossHousehold));
        }
    }

    private java.util.Optional<Household> findHouseholdBySerialFlexible(String rawSerial) {
        String normalized = IdentifierNormalizer.normalizeHouseholdSerial(rawSerial);
        if (normalized == null) {
            return java.util.Optional.empty();
        }
        return householdRepository.findBySerialNumberIgnoreCase(rawSerial)
                .or(() -> householdRepository.findBySerialNumberIgnoreCase(normalized))
                .or(() -> householdRepository.findBySerialNumberIgnoreCase(
                        IdentifierNormalizer.translateMyanmarDigits(normalized)))
                .or(() -> householdRepository.findBySerialNumberIgnoreCase(
                        IdentifierNormalizer.toMyanmarDigits(normalized)));
    }

    private boolean isHeadRole(String relationshipToHead) {
        if (relationshipToHead == null) {
            return false;
        }
        String trimmed = relationshipToHead.trim();
        return "Head".equalsIgnoreCase(trimmed) || "အိမ်ထောင်ဦးစီး".equals(trimmed);
    }

    private String clean(String value) {
        return (value != null && !value.isBlank()) ? value.trim() : null;
    }

    public static String redactTargetRef(String nrc, String uid, String serialNumber) {
        if (serialNumber != null && !serialNumber.isBlank()) {
            return "serial=" + serialNumber.trim();
        }
        if (uid != null && !uid.isBlank()) {
            String trimmed = uid.trim();
            String suffix = trimmed.length() > 4 ? trimmed.substring(trimmed.length() - 4) : trimmed;
            return "uid=***" + suffix;
        }
        if (nrc != null && !nrc.isBlank()) {
            String trimmed = nrc.trim();
            String suffix = trimmed.length() > 4 ? trimmed.substring(trimmed.length() - 4) : trimmed;
            return "nrc=***" + suffix;
        }
        return "unknown";
    }
}
