module Rubee
  class RequestLogMiddleware
    def initialize(app)
      @app = app
      @last_cleanup = Time.at(0)
    end

    def call(env)
      logging = Rubee::Configuration.logging
      return @app.call(env) unless Rubee::LogStore.enabled? && logging.fetch(:request_logging, true)

      started_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      status, headers, body = @app.call(env)
      record(env, status, started_at)
      [status, headers, body]
    rescue StandardError => error
      Rubee::LogStore.record(
        level: :error,
        message: error.message,
        context: request_context(env).merge(exception: error.class.name, backtrace: error.backtrace&.first(20)),
      )
      raise
    end

    private

    def record(env, status, started_at)
      cleanup_if_needed
      Rubee::LogStore.record(
        level: status.to_i >= 500 ? :error : (status.to_i >= 400 ? :warn : :info),
        message: "#{env['REQUEST_METHOD']} #{env['PATH_INFO']} -> #{status}",
        context: request_context(env).merge(status: status, duration_ms: elapsed_ms(started_at)),
      )
    end

    def request_context(env)
      {
        request_id: env['HTTP_X_REQUEST_ID'],
        request_method: env['REQUEST_METHOD'],
        path: env['PATH_INFO'],
        remote_ip: env['REMOTE_ADDR'],
        user_agent: env['HTTP_USER_AGENT'],
      }
    end

    def elapsed_ms(started_at)
      ((Process.clock_gettime(Process::CLOCK_MONOTONIC) - started_at) * 1000).round(2)
    end

    def cleanup_if_needed
      return if Time.now - @last_cleanup < 3_600

      Rubee::LogStore.purge!
      @last_cleanup = Time.now
    end
  end
end
