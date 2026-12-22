FactoryBot.define do
  factory :tenant do
    sequence(:name) { |n| "Tenant #{n}" }
    industry { "Technology" }
  end

  factory :user do
    tenant
    sequence(:email) { |n| "user#{n}@example.test" }
    name { "Test User" }
    password { "demo-password" }
    role { "contributor" }

    trait(:admin)   { role { "admin" } }
    trait(:auditor) { role { "auditor" } }

    # Test setup builds users for whichever tenant it names, often before any
    # Current.tenant exists, and sometimes for two tenants in one example.
    # That is deliberate cross-tenant work, so it says so rather than leaving
    # the fence off the model.
    #
    # Both hooks are needed: Rails evaluates the default scope inside
    # User.new as well (to seed attributes), so wrapping only the save would
    # still raise during build.
    initialize_with { User.unscoped_across_tenants { User.new(attributes) } }
    to_create { |instance| User.unscoped_across_tenants { instance.save! } }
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

  factory :evidence_requirement do
    control
    artefact_type { "approved_policy" }
    summary { "An approved policy covering the control." }
    validity_days { 365 }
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
