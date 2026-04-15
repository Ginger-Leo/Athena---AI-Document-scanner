require "test_helper"

class HomepageTest < ActionDispatch::IntegrationTest
  test "root redirects to login when not logged in" do
    get root_path

    assert_redirected_to new_session_path

    follow_redirect!
    assert_response :success
    assert_select "h1", text: "Log in"
  end

  test "root shows logout button when logged in" do
    user = User.create!(
      email: "mini-task@example.com",
      password: "password123",
      password_confirmation: "password123"
    )

    post session_path, params: { email: user.email, password: "password123" }
    follow_redirect!

    assert_response :success
    assert_select "button", text: "Log out"
  end
end
