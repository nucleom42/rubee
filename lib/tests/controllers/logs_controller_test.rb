require_relative '../test_helper'

class LogsControllerTest < Minitest::Test
  include Rack::Test::Methods

  def app
    Rubee::Application.instance
  end

  def setup
    Rubee::Configuration.setup(:test) do |config|
      config.logging = {
        env: :test,
        enabled: false,
        request_logging: false,
        dashboard_path: '/internal/logs',
        dashboard_authorizer: ->(request) { request.get_header('HTTP_X_LOG_TOKEN') == 'test-token' },
      }
    end
  end

  def teardown
    Rubee::Configuration.setup(:test) do |config|
      config.logging = {
        env: :test,
        enabled: false,
        dashboard_path: '/rubee/logs',
        dashboard_authorizer: nil,
      }
    end
  end

  def test_dashboard_requires_configured_authorizer
    get('/internal/logs')

    assert_equal(403, last_response.status)
  end

  def test_dashboard_uses_configured_path_and_renders_erb_view
    get('/internal/logs', {}, { 'HTTP_X_LOG_TOKEN' => 'test-token' })

    assert_equal(200, last_response.status)
    assert_includes(last_response.headers['content-type'], 'text/html')
    assert_includes(last_response.body, '<title>Server logs</title>')
    assert_includes(last_response.body, '<h1>Server logs</h1>')
    assert_includes(last_response.body, '<form id="filters">')
    assert_includes(last_response.body, '<select name="severity">')
    assert_includes(last_response.body, 'id="page-size"')
    assert_includes(last_response.body, '25 per page')
    assert_includes(last_response.body, '100 per page')
    assert_includes(last_response.body, '<input name="query"')
    assert_includes(last_response.body, '<input name="from" type="date"')
    assert_includes(last_response.body, '<input name="to" type="date"')
    assert_includes(last_response.body, 'id="clear-dates"')
    assert_includes(last_response.body, 'id="poll"')
    assert_includes(last_response.body, 'seconds * 1000')
    assert_includes(last_response.body, 'id="previous-page"')
    assert_includes(last_response.body, 'id="next-page"')
    assert_includes(last_response.body, "params.set('limit', String(pageSize))")
    assert_includes(last_response.body, "params.set('offset', String(page * pageSize))")
    assert_includes(last_response.body, 'id="poll-interval"')
    assert_includes(last_response.body, 'seconds * 1000')
    assert_includes(last_response.body, 'id="trace-modal"')
    assert_includes(last_response.body, 'View stack trace')
    assert_includes(last_response.body, 'traceModal.showModal()')
    assert_includes(last_response.body, 'context.backtrace')
    assert_includes(last_response.body, 'request_params')
    assert_includes(last_response.body, 'response_params')
    assert_includes(last_response.body, '<th class="details-column">Details</th>')
    assert_includes(last_response.body, 'id="filter"')
    assert_includes(last_response.body, '.level.error')
    assert_includes(last_response.body, '<table>')
    assert_includes(last_response.body, "fetch('/internal/logs/api?' + params)")
    assert_includes(last_response.body, '/internal/logs/api')
  end

  def test_log_api_uses_same_authorization_and_custom_path
    get('/internal/logs/api?severity=error&query=log-entry-that-does-not-exist', {}, { 'HTTP_X_LOG_TOKEN' => 'test-token' })

    assert_equal(200, last_response.status)
    assert_equal({ 'logs' => [], 'count' => 0 }, JSON.parse(last_response.body))
  end
end
