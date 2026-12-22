namespace :licence do
  desc "Generate a signing keypair. The private half never leaves you."
  task keypair: :environment do
    key = Licensing::Key.generate_keypair
    path = Rails.root.join(Licensing::Key::PUBLIC_KEY_PATH)
    File.write(path, key.public_to_pem)

    puts "Public key written to #{path} — commit this; it ships with the app."
    puts
    puts "Private key — store it in your password manager NOW. It is not saved"
    puts "anywhere by this task, and it cannot be recovered. Losing it means"
    puts "every future licence has to be reissued against a new public key."
    puts
    puts key.private_to_pem
  end

  desc "Issue a licence key: rake licence:issue customer='Acme' seats=25 months=12"
  task issue: :environment do
    pem = ENV["private_key"].presence || ENV.fetch("PRIVATE_KEY", nil)
    pem = File.read(ENV["private_key_file"]) if ENV["private_key_file"].present?
    abort "Set private_key_file=/path/to/key.pem (or private_key=...)" if pem.blank?

    months = (ENV["months"] || 12).to_i
    claims = {
      id: "lic_#{SecureRandom.hex(8)}",
      customer: ENV.fetch("customer"),
      plan: ENV["plan"] || "standard",
      seats: (ENV["seats"] || 25).to_i,
      issued_at: Time.current.iso8601,
      expires_at: months.months.from_now.iso8601
    }

    key = Licensing::Key.issue(private_key: OpenSSL::PKey.read(pem), **claims)

    puts "Licence #{claims[:id]} for #{claims[:customer]}"
    puts "  #{claims[:seats]} seats, #{claims[:plan]}, expires #{claims[:expires_at]}"
    puts
    puts key
  end

  desc "Inspect a key: rake licence:show key=BLN1...."
  task show: :environment do
    puts JSON.pretty_generate(Licensing::Key.verify(ENV.fetch("key")))
  rescue Licensing::Key::Invalid => e
    abort "Refused: #{e.message}"
  end
end

namespace :licence do
  desc "Check in with the vendor. Run daily from cron on the customer's server."
  task heartbeat: :environment do
    status = Licensing::Heartbeat.send!
    puts "Check-in: #{status}"
  end
end
