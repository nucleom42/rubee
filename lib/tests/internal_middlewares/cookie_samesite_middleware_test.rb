require_relative '../test_helper'

class CookieSamesiteMiddlewareTest < Minitest::Test
  def middleware_with(headers)
    app = ->(_env) { [200, headers, []] }
    Rubee::CookieSamesiteMiddleware.new(app)
  end

  def setup
    @previous_rack_env = ENV['RACK_ENV']
    ENV['RACK_ENV'] = 'development'
  end

  def teardown
    ENV['RACK_ENV'] = @previous_rack_env
  end

  def test_patches_each_cookie_when_set_cookie_header_is_an_array
    headers = {
      'Set-Cookie' => [
        'jwt=access-token; path=/; httponly; secure',
        'rubee_refresh=refresh-token; path=/; httponly; secure'
      ]
    }

    _status, patched_headers, _body = middleware_with(headers).call({})

    assert_equal(
      [
        'jwt=access-token; path=/; httponly; SameSite=Lax',
        'rubee_refresh=refresh-token; path=/; httponly; SameSite=Lax'
      ],
      patched_headers['set-cookie']
    )

    refute_includes(patched_headers, 'Set-Cookie')
  end

  def test_patches_each_cookie_when_set_cookie_header_is_a_string
    headers = {
      'Set-Cookie' => "jwt=access-token; path=/; secure\nfoo=bar; path=/"
    }

    _status, patched_headers, _body = middleware_with(headers).call({})

    assert_equal(
      "jwt=access-token; path=/; SameSite=Lax\nfoo=bar; path=/; SameSite=Lax",
      patched_headers['set-cookie']
    )

    refute_includes(patched_headers, 'Set-Cookie')
  end
end
