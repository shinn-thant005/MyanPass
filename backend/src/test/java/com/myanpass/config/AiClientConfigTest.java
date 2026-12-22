package com.myanpass.config;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.datatype.jsr310.JavaTimeModule;
import com.myanpass.ai.FastApiHttpAiClient;
import com.myanpass.ai.MockRuleBasedAiClient;
import com.myanpass.domain.AiStatus;
import com.myanpass.domain.RecordStatus;
import com.myanpass.domain.ViewMode;
import com.myanpass.dto.CrossCheckResponseDto;
import com.myanpass.dto.GraphResponseDto;
import com.myanpass.dto.HouseholdHeaderDto;
import com.myanpass.dto.MemberNodeDto;
import org.junit.jupiter.api.Test;
import org.springframework.http.MediaType;
import org.springframework.test.web.client.MockRestServiceServer;
import org.springframework.web.client.RestClient;

import java.time.Duration;
import java.time.LocalDate;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.not;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.content;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.jsonPath;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.requestTo;
import static org.springframework.test.web.client.response.MockRestResponseCreators.withSuccess;

class AiClientConfigTest {

    @Test
    void buildRestClientBuilder_serializesLocalDateAsIsoStringInsteadOfArray() {
        ObjectMapper objectMapper = new ObjectMapper().registerModule(new JavaTimeModule());
        AiProperties props = new AiProperties("http", "http://localhost:8000", "http://localhost:8000", 5000, null);
        AiClientConfig config = new AiClientConfig();

        RestClient.Builder builder = config.buildRestClientBuilder(props, Duration.ofSeconds(5), objectMapper);
        MockRestServiceServer server = MockRestServiceServer.bindTo(builder).build();
        FastApiHttpAiClient client = new FastApiHttpAiClient(builder.build(), new MockRuleBasedAiClient());

        server.expect(requestTo("http://localhost:8000/ai/v1/cross-check"))
                .andExpect(jsonPath("$.nodes[0].dateOfBirth").value("1978-11-30"))
                .andExpect(jsonPath("$.nodes[0].household.dateOfEntry").value("2021-01-15"))
                .andExpect(content().string(not(containsString("[1978,11,30]"))))
                .andRespond(withSuccess("""
                        {
                          "riskScore": 0,
                          "severity": "LOW",
                          "summary": "မှတ်တမ်း ၁ ခုအတွင်း ကွဲလွဲချက် မတွေ့ရှိပါ။",
                          "findings": [],
                          "aiStatus": "FASTAPI_AI_CONNECTED"
                        }
                        """, MediaType.APPLICATION_JSON));

        HouseholdHeaderDto hh = new HouseholdHeaderDto(
                4L, "တကက-၀၀၃၂၉၀", "TKS", "LWK", LocalDate.of(2021, 1, 15),
                "12", null, null, null, "Street", "Ward", null, null, "Taunggyi",
                "Taunggyi", "PS", "Shan State", 1, 1, LocalDate.of(2025, 2, 1)
        );
        MemberNodeDto member = new MemberNodeDto(
                18L, 4L, "တကက-၀၀၃၂၉၀", 2, 0,
                "မောင်စိုင်းလင်း", "Maung Sai Lin", "မောင်စိုင်းလင်း", "Maung Sai Lin", null,
                (short) 30, (short) 11, (short) 1978, LocalDate.of(1978, 11, 30), "M",
                "ဦးစိုင်းကျော်သူ", null, "ဒေါ်နန်းဆိုင်", 16L, null,
                "သား", "ကျောင်းသား", null, null, null, null,
                "ရှမ်း", "မြန်မာ", "ဗုဒ္ဓ", null,
                null, "တောင်ကြီး", "တောင်ကြီး", RecordStatus.ACTIVE, null, hh
        );

        CrossCheckResponseDto response = client.crossCheck(new GraphResponseDto(
                "serial=တကက-၀၀၃၂၉၀", ViewMode.STANDARD, 2, 1, List.of(member), List.of()
        ));

        assertThat(response.aiStatus()).isEqualTo(AiStatus.FASTAPI_AI_CONNECTED);
        server.verify();
    }
}
