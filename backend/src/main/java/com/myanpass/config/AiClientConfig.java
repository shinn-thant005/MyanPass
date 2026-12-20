package com.myanpass.config;

import com.myanpass.ai.AiClientPort;
import com.myanpass.ai.FastApiHttpAiClient;
import com.myanpass.ai.MockRuleBasedAiClient;
import org.springframework.beans.factory.annotation.Qualifier;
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
        return new FastApiHttpAiClient(
                buildRestClient(aiProperties, Duration.ofMillis(aiProperties.timeoutMs())),
                mockClient
        );
    }

    @Bean
    @Qualifier("documentExtractRestClient")
    public RestClient documentExtractRestClient(AiProperties aiProperties) {
        return buildRestClient(
                aiProperties,
                Duration.ofMillis(aiProperties.effectiveExtractTimeoutMs())
        );
    }

    private RestClient buildRestClient(AiProperties aiProperties, Duration timeout) {
        SimpleClientHttpRequestFactory requestFactory = new SimpleClientHttpRequestFactory();
        requestFactory.setConnectTimeout(timeout);
        requestFactory.setReadTimeout(timeout);

        RestClient.Builder builder = RestClient.builder()
                .baseUrl(aiProperties.effectiveFastApiBaseUrl())
                .requestFactory(requestFactory);
        if (aiProperties.internalServiceKey() != null && !aiProperties.internalServiceKey().isBlank()) {
            builder.defaultHeader("X-Internal-Service-Key", aiProperties.internalServiceKey());
        }
        return builder.build();
    }
}
