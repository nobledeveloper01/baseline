
FactoryBot.define do
  factory :connector do
    name { "GitHub #{SecureRandom.hex(3)}" }
    kind { "github_branch_protection" }
    config { { "owner" => "acme", "repo" => "platform", "token_env" => "GH_TEST_TOKEN" } }
    expected_interval_hours { 24 }
    enabled { true }
    last_success_at { Time.current }
  end

  factory :collection_run do
    connector
    status { "succeeded" }
    started_at { Time.current }
    finished_at { Time.current }
  end
end

FactoryBot.define do
  factory :clause do
    sequence(:code) { |n| "9.#{n}" }
    title { "Clause #{code}" }
    guidance { { "purpose" => "purpose", "steps" => [ "step one" ] } }
  end

  factory :clause_adoption do
    clause
    status { "not_started" }
  end
end
