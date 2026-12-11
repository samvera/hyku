# frozen_string_literal: true

# Most pages 500 without Redis, so /healthz/all must fail too; plain /healthz (the k8s probes) stays dependency-free.
OkComputer::Registry.register 'redis',
                              OkComputer::RedisCheck.new(Rails.application.config_for(:redis).merge(timeout: 2))
