package com.myanpass.config;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.SerializationFeature;
import com.myanpass.ai.AiClientPort;
import com.myanpass.ai.FastApiHttpAiClient;
import com.myanpass.ai.MockRuleBasedAiClient;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Primary;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.http.converter.json.MappingJackson2HttpMessageConverter;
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
    public AiClientPort aiClientPort(
            AiProperties aiProperties,
            MockRuleBasedAiClient mockClient,
            ObjectMapper objectMapper
    ) {
        if (!aiProperties.isHttpMode()) {
            return mockClient;
        }
        return new FastApiHttpAiClient(
                buildRestClient(aiProperties, Duration.ofMillis(aiProperties.timeoutMs()), objectMapper),
                mockClient
        );
    }

    RestClient buildRestClient(AiProperties aiProperties, Duration timeout, ObjectMapper objectMapper) {
        return buildRestClientBuilder(aiProperties, timeout, objectMapper).build();
    }

    RestClient.Builder buildRestClientBuilder(AiProperties aiProperties, Duration timeout, ObjectMapper objectMapper) {
        SimpleClientHttpRequestFactory requestFactory = new SimpleClientHttpRequestFactory();
        requestFactory.setConnectTimeout(timeout);
        requestFactory.setReadTimeout(timeout);

        ObjectMapper isoMapper = objectMapper.copy()
                .disable(SerializationFeature.WRITE_DATES_AS_TIMESTAMPS);
        MappingJackson2HttpMessageConverter jacksonConverter =
                new MappingJackson2HttpMessageConverter(isoMapper);

        RestClient.Builder builder = RestClient.builder()
                .baseUrl(aiProperties.effectiveFastApiBaseUrl())
                .requestFactory(requestFactory)
                .messageConverters(converters -> {
                    converters.removeIf(c -> c instanceof MappingJackson2HttpMessageConverter);
                    converters.add(0, jacksonConverter);
                });
        if (aiProperties.internalServiceKey() != null && !aiProperties.internalServiceKey().isBlank()) {
            builder.defaultHeader("X-Internal-Service-Key", aiProperties.internalServiceKey());
        }
        return builder;
    }
}
