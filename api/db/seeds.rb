%w[admin staff client].each do |role|
  User.find_or_create_by!(email: "#{role}@forno.test") do |user|
    user.assign_attributes(name: role.capitalize, role: role, phone: '4300000000',
                           password: ENV.fetch('DEMO_PASSWORD'), confirmed_at: Time.current)
  end
end
[
  ['Margherita', 'Tomate italiano, muçarela fresca e manjericão', 4200],
  ['Calabresa', 'Calabresa artesanal, cebola roxa e orégano', 4600],
  ['Quatro queijos', 'Muçarela, parmesão, gorgonzola e requeijão', 5200],
  ['Portuguesa', 'Presunto, ovos, cebola roxa e azeitonas', 4900],
  ['Funghi', 'Cogumelos salteados, alho e tomilho', 5400],
  ['Napolitana', 'Tomate em rodelas, parmesão e alho', 4400]
].each do |name, description, price|
  Pizza.create_with(description: description, price: price).find_or_create_by!(name: name)
end
8.times do |i|
  PickupSlot.create_with(capacity: 4).find_or_create_by!(starts_at: Time.current.beginning_of_hour + (i + 2) * 30.minutes)
end
