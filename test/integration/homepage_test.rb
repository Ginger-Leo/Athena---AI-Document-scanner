require "test_helper"

class HomepageTest < ActionDispatch::IntegrationTest
  test "root redirects to login when not logged in" do
    get root_path

    assert_redirected_to new_session_path

    follow_redirect!
    assert_response :success
    assert_select "h1", text: "Log in"
  end
end