FactoryBot.define do
  factory :tenant do
    sequence(:name) { |n| "Tenant #{n}" }
    industry { "Technology" }
  end

  factory :user do
    tenant
    sequence(:email) { |n| "user#{n}@example.test" }
    name { "Test User" }
    password { "password123" }
    role { "contributor" }

    trait(:admin)   { role { "admin" } }
    trait(:auditor) { role { "auditor" } }
  end

  factory :framework do
    sequence(:code) { |n| "FW#{n}" }
    name { "Test Framework" }
    version { "1.0" }
  end

  factory :control do
    framework
    sequence(:code) { |n| "C.#{n}" }
    title { "A control" }
    category { "Technological" }
  end

  factory :control_adoption do
    # No tenant here on purpose. TenantScoped stamps Current.tenant on
    # validation; a factory that minted its own would never match it. Pass
    # tenant: explicitly when a spec needs to name one.
    control
    status { "not_implemented" }
  end

  factory :risk do
    # No tenant here on purpose. TenantScoped stamps Current.tenant on
    # validation; a factory that minted its own would never match it. Pass
    # tenant: explicitly when a spec needs to name one.
    title { "A risk" }
    inherent_likelihood { 3 }
    inherent_impact { 3 }
  end

  factory :evidence do
    # No tenant here on purpose. TenantScoped stamps Current.tenant on
    # validation; a factory that minted its own would never match it. Pass
    # tenant: explicitly when a spec needs to name one.
    control_adoption
    title { "Evidence pack" }
    kind { "document" }
    collected_on { Date.current }
  end
end
