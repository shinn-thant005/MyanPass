package com.myanpass.config;

import com.myanpass.ai.AiClientPort;
import com.myanpass.ai.FastApiHttpAiClient;
import com.myanpass.ai.MockRuleBasedAiClient;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Primary;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.web.client.RestClient;

import java.time.Duration;

@Configuration
public class AiClientConfig {

    @Bean
    public MockRuleBasedAiClient mockRuleBasedAiClient() {
        return new MockRuleBasedAiClient();
    }

    @Bean
    @Primary
    public AiClientPort aiClientPort(AiProperties aiProperties, MockRuleBasedAiClient mockClient) {
        if (!aiProperties.isHttpMode()) {
            return mockClient;
        }
        SimpleClientHttpRequestFactory requestFactory = new SimpleClientHttpRequestFactory();
        Duration timeout = Duration.ofMillis(aiProperties.timeoutMs());
        requestFactory.setConnectTimeout(timeout);
        requestFactory.setReadTimeout(timeout);

        RestClient.Builder builder = RestClient.builder()
                .baseUrl(aiProperties.baseUrl())
                .requestFactory(requestFactory);
        if (aiProperties.internalServiceKey() != null && !aiProperties.internalServiceKey().isBlank()) {
            builder.defaultHeader("X-Internal-Service-Key", aiProperties.internalServiceKey());
        }
        return new FastApiHttpAiClient(builder.build(), mockClient);
    }
}
