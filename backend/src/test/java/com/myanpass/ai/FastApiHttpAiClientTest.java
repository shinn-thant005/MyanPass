package com.myanpass.ai;

import com.myanpass.domain.AiStatus;
import com.myanpass.domain.Severity;
import com.myanpass.domain.ViewMode;
import com.myanpass.dto.CrossCheckResponseDto;
import com.myanpass.dto.GraphResponseDto;
import com.myanpass.dto.ParsedIntentDto;
import org.junit.jupiter.api.Test;
import org.springframework.http.MediaType;
import org.springframework.test.web.client.MockRestServiceServer;
import org.springframework.web.client.RestClient;

import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.content;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.jsonPath;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.requestTo;
import static org.springframework.test.web.client.response.MockRestResponseCreators.withServerError;
import static org.springframework.test.web.client.response.MockRestResponseCreators.withSuccess;

class FastApiHttpAiClientTest {

    @Test
    void parseIntent_mapsTeammateApiAiQueryContract() {
        RestClient.Builder builder = RestClient.builder().baseUrl("http://localhost:8000");
        MockRestServiceServer server = MockRestServiceServer.bindTo(builder).build();
        FastApiHttpAiClient client = new FastApiHttpAiClient(builder.build(), new MockRuleBasedAiClient());

        server.expect(requestTo("http://localhost:8000/api/ai/query"))
                .andExpect(content().contentTypeCompatibleWith(MediaType.APPLICATION_JSON))
                .andExpect(jsonPath("$.query").value("Show profession hierarchy for HH-101"))
                .andRespond(withSuccess("""
                        {
                          "action": "attribute_hierarchy",
                          "target_type": "household",
                          "target_value": "101",
                          "degree": null,
                          "display_fields": ["profession"],
                          "clarification_reason": null
                        }
                        """, MediaType.APPLICATION_JSON));

        ParsedIntentDto result = client.parseIntent("Show profession hierarchy for HH-101");

        assertThat(result.serialNumber()).isEqualTo("HH-101");
        assertThat(result.degree()).isEqualTo(2);
        assertThat(result.viewMode()).isEqualTo(ViewMode.PROFESSION);
        assertThat(result.aiStatus()).isEqualTo(AiStatus.FASTAPI_AI_CONNECTED);
        assertThat(result.confidence()).isGreaterThan(0.8);
        server.verify();
    }

    @Test
    void parseIntent_mapsNrcOriginCityAndClarificationReason() {
        RestClient.Builder builder = RestClient.builder().baseUrl("http://localhost:8000");
        MockRestServiceServer server = MockRestServiceServer.bindTo(builder).build();
        FastApiHttpAiClient client = new FastApiHttpAiClient(builder.build(), new MockRuleBasedAiClient());

        server.expect(requestTo("http://localhost:8000/api/ai/query"))
                .andRespond(withSuccess("""
                        {
                          "action": "origin_lookup",
                          "target_type": "nrc",
                          "target_value": "12/TaMaNa(N)142856",
                          "degree": 1,
                          "display_fields": ["origin_city"],
                          "clarification_reason": "Multiple matching records found; please confirm household."
                        }
                        """, MediaType.APPLICATION_JSON));

        ParsedIntentDto result = client.parseIntent("Show origin for 12/TaMaNa(N)142856");

        assertThat(result.nrcNumber()).isEqualTo("12/TaMaNa(N)142856");
        assertThat(result.degree()).isEqualTo(1);
        assertThat(result.viewMode()).isEqualTo(ViewMode.ORIGIN_CITY);
        assertThat(result.explanation()).contains("Multiple matching records found");
        assertThat(result.aiStatus()).isEqualTo(AiStatus.FASTAPI_AI_CONNECTED);
        server.verify();
    }

    @Test
    void parseIntent_mapsFiltersProfessionCleanly() {
        RestClient.Builder builder = RestClient.builder().baseUrl("http://localhost:8000");
        MockRestServiceServer server = MockRestServiceServer.bindTo(builder).build();
        FastApiHttpAiClient client = new FastApiHttpAiClient(builder.build(), new MockRuleBasedAiClient());

        server.expect(requestTo("http://localhost:8000/api/ai/query"))
                .andRespond(withSuccess("""
                        {
                          "action": "attribute_hierarchy",
                          "target_type": "nrc",
                          "target_value": "12/TaMaNa(N)142856",
                          "degree": 2,
                          "display_fields": ["profession"],
                          "clarification_reason": null,
                          "filters": {
                            "profession": "teacher",
                            "current_city": null,
                            "origin_city": null,
                            "sex": null,
                            "record_status": null
                          }
                        }
                        """, MediaType.APPLICATION_JSON));

        ParsedIntentDto result = client.parseIntent("Find all relatives with profession 'teacher' for NRC 12/TaMaNa(N)142856");

        assertThat(result.nrcNumber()).isEqualTo("12/TaMaNa(N)142856");
        assertThat(result.viewMode()).isEqualTo(ViewMode.PROFESSION);
        assertThat(result.filters()).isNotNull();
        assertThat(result.filters().profession()).isEqualTo("teacher");
        assertThat(result.filters().currentCity()).isNull();
        assertThat(result.aiStatus()).isEqualTo(AiStatus.FASTAPI_AI_CONNECTED);
        server.verify();
    }

    @Test
    void parseIntent_fallsBackToDegradedMockWhenFastApiFails() {
        RestClient.Builder builder = RestClient.builder().baseUrl("http://localhost:8000");
        MockRestServiceServer server = MockRestServiceServer.bindTo(builder).build();
        FastApiHttpAiClient client = new FastApiHttpAiClient(builder.build(), new MockRuleBasedAiClient());

        server.expect(requestTo("http://localhost:8000/api/ai/query"))
                .andRespond(withServerError());

        ParsedIntentDto result = client.parseIntent("Show profession hierarchy for HH-101");

        assertThat(result.serialNumber()).isEqualTo("HH-101");
        assertThat(result.viewMode()).isEqualTo(ViewMode.PROFESSION);
        assertThat(result.aiStatus()).isEqualTo(AiStatus.DEGRADED);
        server.verify();
    }

    @Test
    void crossCheck_fallsBackToDegradedMockWhenFastApiFails() {
        RestClient.Builder builder = RestClient.builder().baseUrl("http://localhost:8000");
        MockRestServiceServer server = MockRestServiceServer.bindTo(builder).build();
        FastApiHttpAiClient client = new FastApiHttpAiClient(builder.build(), new MockRuleBasedAiClient());

        server.expect(requestTo("http://localhost:8000/ai/v1/cross-check"))
                .andRespond(withServerError());

        GraphResponseDto emptyGraph = new GraphResponseDto("serial=HH-101", ViewMode.STANDARD, 2, 0, List.of(), List.of());
        CrossCheckResponseDto result = client.crossCheck(emptyGraph);

        assertThat(result.aiStatus()).isEqualTo(AiStatus.DEGRADED);
        assertThat(result.severity()).isEqualTo(Severity.LOW);
        assertThat(result.summary()).contains("FastAPI AI ဝန်ဆောင်မှုသို့ မချိတ်ဆက်နိုင်သဖြင့်");
        server.verify();
    }

    @Test
    void parseIntent_normalizesNaingNrcAndPreservesActionAndDisplayFields() {
        RestClient.Builder builder = RestClient.builder().baseUrl("http://localhost:8000");
        MockRestServiceServer server = MockRestServiceServer.bindTo(builder).build();
        FastApiHttpAiClient client = new FastApiHttpAiClient(builder.build(), new MockRuleBasedAiClient());

        server.expect(requestTo("http://localhost:8000/api/ai/query"))
                .andRespond(withSuccess("""
                        {
                          "action": "cross_check",
                          "target_type": "nrc",
                          "target_value": "12 / TaMaNa (Naing) 142856",
                          "degree": 3,
                          "display_fields": ["city", "origin_city"],
                          "clarification_reason": null
                        }
                        """, MediaType.APPLICATION_JSON));

        ParsedIntentDto result = client.parseIntent("Cross-check 12 / TaMaNa (Naing) 142856");

        assertThat(result.nrcNumber()).isEqualTo("12/TaMaNa(N)142856");
        assertThat(result.action()).isEqualTo("cross_check");
        assertThat(result.displayFields()).containsExactly("city", "origin_city");
        assertThat(result.viewMode()).isEqualTo(ViewMode.CITY);
        assertThat(result.degree()).isEqualTo(3);
        server.verify();
    }

    @Test
    void parseIntent_normalizesMyanmarDigitHouseholdSerial() {
        RestClient.Builder builder = RestClient.builder().baseUrl("http://localhost:8000");
        MockRestServiceServer server = MockRestServiceServer.bindTo(builder).build();
        FastApiHttpAiClient client = new FastApiHttpAiClient(builder.build(), new MockRuleBasedAiClient());

        server.expect(requestTo("http://localhost:8000/api/ai/query"))
                .andRespond(withSuccess("""
                        {
                          "action": "family_tree",
                          "target_type": "household",
                          "target_value": "၁၀၁",
                          "degree": 2,
                          "display_fields": [],
                          "clarification_reason": null
                        }
                        """, MediaType.APPLICATION_JSON));

        ParsedIntentDto result = client.parseIntent("အိမ်ထောင်စုအမှတ် ၁၀၁ ပြပါ");

        assertThat(result.serialNumber()).isEqualTo("HH-101");
        assertThat(result.action()).isEqualTo("family_tree");
        assertThat(result.displayFields()).isEmpty();
        server.verify();
    }

    @Test
    void parseIntent_routesMisclassifiedHouseholdNrcToNrcNumber() {
        RestClient.Builder builder = RestClient.builder().baseUrl("http://localhost:8000");
        MockRestServiceServer server = MockRestServiceServer.bindTo(builder).build();
        FastApiHttpAiClient client = new FastApiHttpAiClient(builder.build(), new MockRuleBasedAiClient());

        server.expect(requestTo("http://localhost:8000/api/ai/query"))
                .andRespond(withSuccess("""
                        {
                          "action": "attribute_hierarchy",
                          "target_type": "household",
                          "target_value": "12/TaMaNa(N)142856",
                          "degree": 2,
                          "display_fields": ["profession"],
                          "clarification_reason": null
                        }
                        """, MediaType.APPLICATION_JSON));

        ParsedIntentDto result = client.parseIntent("Show 2-degree profession hierarchy for 12/TaMaNa(N)142856");

        assertThat(result.nrcNumber()).isEqualTo("12/TaMaNa(N)142856");
        assertThat(result.serialNumber()).isNull();
        assertThat(result.viewMode()).isEqualTo(ViewMode.PROFESSION);
        assertThat(result.degree()).isEqualTo(2);
        assertThat(result.aiStatus()).isEqualTo(AiStatus.FASTAPI_AI_CONNECTED);
        server.verify();
    }

    @Test
    void parseIntent_resolvesRaceNationalityAndReligionViewModes() {
        RestClient.Builder builder = RestClient.builder().baseUrl("http://localhost:8000");
        MockRestServiceServer server = MockRestServiceServer.bindTo(builder).build();
        FastApiHttpAiClient client = new FastApiHttpAiClient(builder.build(), new MockRuleBasedAiClient());

        server.expect(requestTo("http://localhost:8000/api/ai/query"))
                .andRespond(withSuccess("""
                        {"action":"attribute_hierarchy","target_type":"household","target_value":"တမန-၀၁၄၈၂၅","degree":2,"display_fields":["လူမျိုး"],"clarification_reason":null}
                        """, MediaType.APPLICATION_JSON));
        server.expect(requestTo("http://localhost:8000/api/ai/query"))
                .andRespond(withSuccess("""
                        {"action":"attribute_hierarchy","target_type":"household","target_value":"တမန-၀၁၄၈၂၅","degree":2,"display_fields":["citizenship"],"clarification_reason":null}
                        """, MediaType.APPLICATION_JSON));
        server.expect(requestTo("http://localhost:8000/api/ai/query"))
                .andRespond(withSuccess("""
                        {"action":"attribute_hierarchy","target_type":"household","target_value":"တမန-၀၁၄၈၂၅","degree":2,"display_fields":["ဘာသာ"],"clarification_reason":null}
                        """, MediaType.APPLICATION_JSON));
        server.expect(requestTo("http://localhost:8000/api/ai/query"))
                .andRespond(withSuccess("""
                        {"action":"attribute_hierarchy","target_type":"household","target_value":"HH-101","degree":2,"display_fields":["ethnicity"],"clarification_reason":null}
                        """, MediaType.APPLICATION_JSON));

        assertThat(client.parseIntent("လူမျိုး တမန-၀၁၄၈၂၅").viewMode()).isEqualTo(ViewMode.RACE);
        assertThat(client.parseIntent("နိုင်ငံသား တမန-၀၁၄၈၂၅").viewMode()).isEqualTo(ViewMode.NATIONALITY);
        assertThat(client.parseIntent("ဘာသာ တမန-၀၁၄၈၂၅").viewMode()).isEqualTo(ViewMode.RELIGION);
        assertThat(client.parseIntent("ethnicity HH-101").viewMode()).isEqualTo(ViewMode.RACE);

        server.verify();
    }
}
