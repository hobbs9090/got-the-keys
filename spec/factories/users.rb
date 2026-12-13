FactoryBot.define do
  factory :user do
    first_name { 'Test' }
    last_name { 'User' }
    mobile_number { '07595 123456' }
    language { 'en' }
    terms_of_service { '1' }
    sequence(:email) { |n| "user#{n}@example.com" }
    password { 'changeme123' }
    password_confirmation { 'changeme123' }
    admin_provisioned { false }
    confirmed_at { Time.current }

    # A freshly self-registered account that hasn't clicked the email link yet.
    trait :unconfirmed do
      confirmed_at { nil }
    end

    trait :admin_provisioned do
      mobile_number { nil }
      admin_provisioned { true }
    end
  end
end
