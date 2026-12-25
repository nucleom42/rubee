require_relative '../test_helper'

class RequestLogMiddlewareTest < Minitest::Test
  def setup
    @original = Rubee::Configuration.logging
  end

  def teardown
    Rubee::Configuration.setup(:test) { |config| config.logging = @original.merge(env: :test) }
  end

  def test_disabled_logging_does_not_register_requests
    Rubee::Configuration.setup(:test) do |config|
      config.logging = { env: :test, enabled: false, request_logging: true }
    end
    calls = 0
    Rubee::LogStore.stub(:record, ->(**) { calls += 1 }) do
      response = Rubee::RequestLogMiddleware.new(->(_) { [200, {}, []] }).call('REQUEST_METHOD' => 'GET', 'PATH_INFO' => '/')
      assert_equal(200, response.first)
    end
    assert_equal(0, calls)
  end

  def test_request_logging_can_be_disabled_while_other_logging_remains_enabled
    Rubee::Configuration.setup(:test) do |config|
      config.logging = { env: :test, enabled: true, request_logging: false }
    end
    calls = 0
    Rubee::LogStore.stub(:record, ->(**) { calls += 1 }) do
      Rubee::RequestLogMiddleware.new(->(_) { [200, {}, []] }).call('REQUEST_METHOD' => 'GET', 'PATH_INFO' => '/')
    end
    assert_equal(0, calls)
  end

  def test_request_logs_include_endpoint_and_request_response_details
    Rubee::Configuration.setup(:test) do |config|
      config.logging = { env: :test, enabled: true, request_logging: true }
    end
    captured = nil
    app = ->(_) { [200, { 'Content-Type' => 'application/json' }, ['{"ok":true}']] }
    env = {
      'REQUEST_METHOD' => 'POST',
      'PATH_INFO' => '/companies',
      'QUERY_STRING' => 'name=Test&password=secret',
      'rubee.log.source' => 'CompaniesController',
      'rubee.log.method' => 'create',
    }

    Rubee::LogStore.stub(:record, ->(**attributes) { captured = attributes }) do
      Rubee::RequestLogMiddleware.new(app).call(env)
    end

    assert_equal 'CompaniesController', captured[:context][:source]
    assert_equal 'create', captured[:context][:method]
    assert_equal 'Test', captured[:context][:request_params]['name']
    assert_equal '[REDACTED]', captured[:context][:request_params]['password']
    assert_equal({ 'ok' => true }, captured[:context][:response_params])
  end
end
