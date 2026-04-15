class User < ApplicationRecord
  has_secure_password

  before_validation :normalize_email

  validates :email,
    presence: true,
    length: { maximum: 255 },
    format: { with: URI::MailTo::EMAIL_REGEXP },
    uniqueness: { case_sensitive: false }

  private

  def normalize_email
    self.email = email.to_s.unicode_normalize(:nfkc).strip.downcase
  end
end
