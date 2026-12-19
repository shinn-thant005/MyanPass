package com.myanpass.repository;

import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Repository;

import java.util.LinkedHashMap;
import java.util.Map;

@Repository
public class HouseholdGraphQueryRepository {

    private static final int MAX_RETURNED_NODES = 250;

    private static final String RECURSIVE_BY_MEMBER_SQL = """
            WITH RECURSIVE
            kin_edges AS (
                SELECT id AS src_id, father_id AS dst_id FROM household_members WHERE father_id IS NOT NULL
                UNION
                SELECT father_id AS src_id, id AS dst_id FROM household_members WHERE father_id IS NOT NULL
                UNION
                SELECT id AS src_id, mother_id AS dst_id FROM household_members WHERE mother_id IS NOT NULL
                UNION
                SELECT mother_id AS src_id, id AS dst_id FROM household_members WHERE mother_id IS NOT NULL
                UNION
                SELECT id AS src_id, spouse_id AS dst_id FROM household_members WHERE spouse_id IS NOT NULL
                UNION
                SELECT spouse_id AS src_id, id AS dst_id FROM household_members WHERE spouse_id IS NOT NULL
            ),
            graph_walk(member_id, depth, path) AS (
                SELECT m.id, 0, ARRAY[m.id]
                FROM household_members m
                WHERE m.id = :seedMemberId
                UNION ALL
                SELECT ke.dst_id, gw.depth + 1, gw.path || ke.dst_id
                FROM graph_walk gw
                JOIN kin_edges ke ON ke.src_id = gw.member_id
                WHERE gw.depth < :maxDegree
                  AND NOT (ke.dst_id = ANY(gw.path))
            )
            SELECT member_id, MIN(depth) AS min_depth
            FROM graph_walk
            GROUP BY member_id
            ORDER BY min_depth ASC, member_id ASC
            LIMIT :maxNodes
            """;

    private static final String RECURSIVE_BY_HOUSEHOLD_SQL = """
            WITH RECURSIVE
            kin_edges AS (
                SELECT id AS src_id, father_id AS dst_id FROM household_members WHERE father_id IS NOT NULL
                UNION
                SELECT father_id AS src_id, id AS dst_id FROM household_members WHERE father_id IS NOT NULL
                UNION
                SELECT id AS src_id, mother_id AS dst_id FROM household_members WHERE mother_id IS NOT NULL
                UNION
                SELECT mother_id AS src_id, id AS dst_id FROM household_members WHERE mother_id IS NOT NULL
                UNION
                SELECT id AS src_id, spouse_id AS dst_id FROM household_members WHERE spouse_id IS NOT NULL
                UNION
                SELECT spouse_id AS src_id, id AS dst_id FROM household_members WHERE spouse_id IS NOT NULL
            ),
            graph_walk(member_id, depth, path) AS (
                SELECT m.id, 0, ARRAY[m.id]
                FROM household_members m
                WHERE m.household_id = :seedHouseholdId
                UNION ALL
                SELECT ke.dst_id, gw.depth + 1, gw.path || ke.dst_id
                FROM graph_walk gw
                JOIN kin_edges ke ON ke.src_id = gw.member_id
                WHERE gw.depth < :maxDegree
                  AND NOT (ke.dst_id = ANY(gw.path))
            )
            SELECT member_id, MIN(depth) AS min_depth
            FROM graph_walk
            GROUP BY member_id
            ORDER BY min_depth ASC, member_id ASC
            LIMIT :maxNodes
            """;

    private final NamedParameterJdbcTemplate jdbcTemplate;

    public HouseholdGraphQueryRepository(NamedParameterJdbcTemplate jdbcTemplate) {
        this.jdbcTemplate = jdbcTemplate;
    }

    public Map<Long, Integer> traverseFromMember(long seedMemberId, int maxDegree) {
        MapSqlParameterSource params = new MapSqlParameterSource()
                .addValue("seedMemberId", seedMemberId)
                .addValue("maxDegree", maxDegree)
                .addValue("maxNodes", MAX_RETURNED_NODES);
        return executeTraversal(RECURSIVE_BY_MEMBER_SQL, params);
    }

    public Map<Long, Integer> traverseFromHousehold(long seedHouseholdId, int maxDegree) {
        MapSqlParameterSource params = new MapSqlParameterSource()
                .addValue("seedHouseholdId", seedHouseholdId)
                .addValue("maxDegree", maxDegree)
                .addValue("maxNodes", MAX_RETURNED_NODES);
        return executeTraversal(RECURSIVE_BY_HOUSEHOLD_SQL, params);
    }

    private Map<Long, Integer> executeTraversal(String sql, MapSqlParameterSource params) {
        Map<Long, Integer> memberDepths = new LinkedHashMap<>();
        jdbcTemplate.query(sql, params, rs -> {
            memberDepths.put(rs.getLong("member_id"), rs.getInt("min_depth"));
        });
        return memberDepths;
    }
}
