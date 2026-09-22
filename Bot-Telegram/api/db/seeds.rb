# Creates the first admin from the environment so no credential ever lands in
# the repository. Re-running is safe: the password is only reset when the
# account does not exist yet.
email = ENV.fetch("ADMIN_EMAIL", "admin@bot.local")
password = ENV["ADMIN_PASSWORD"]

if password.blank?
  warn "[seeds] ADMIN_PASSWORD no está definido; no se creó ningún admin."
elsif AdminUser.exists?(email: email.downcase)
  puts "[seeds] El admin #{email} ya existe."
else
  AdminUser.create!(email: email, password: password)
  puts "[seeds] Admin creado: #{email}"
end
