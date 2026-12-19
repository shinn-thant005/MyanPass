package com.myanpass;

import com.myanpass.config.AiProperties;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.boot.context.properties.EnableConfigurationProperties;

@SpringBootApplication
@EnableConfigurationProperties(AiProperties.class)
public class MyanPassApplication {

    public static void main(String[] args) {
        SpringApplication.run(MyanPassApplication.class, args);
    }
}
