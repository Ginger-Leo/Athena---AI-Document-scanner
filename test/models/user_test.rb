require "test_helper"

class UserTest < ActiveSupport::TestCase
  test "normalizes email before validation" do
    user = User.new(
      email: "  USER@Example.COM  ",
      password: "password123",
      password_confirmation: "password123"
    )

    assert user.valid?
    assert_equal "user@example.com", user.email
  end

  test "rejects malformed or unsafe email input" do
    user = User.new(
      email: "' OR 1=1; --",
      password: "password123",
      password_confirmation: "password123"
    )

    assert_not user.valid?
    assert_includes user.errors[:email], "is invalid"
  end

  test "rejects script-like email input" do
    user = User.new(
      email: "<script>alert(1)</script>@example.com",
      password: "password123",
      password_confirmation: "password123"
    )

    assert_not user.valid?
    assert_includes user.errors[:email], "is invalid"
  end
end
