namespace :plans do
  desc "Troca o plano de uma organização: bin/rails 'plans:set[slug-da-organizacao,growth]'"
  task :set, %i[slug plan] => :environment do |_task, args|
    abort "Plano desconhecido. Use: #{Plan.keys.join(', ')}" unless Plan.keys.include?(args[:plan])
    organization = Organization.find_by(slug: args[:slug]) || abort("Organização não encontrada: #{args[:slug]}")

    Plans::Change.call(organization: organization, plan: args[:plan])
    puts "#{organization.name}: plano #{organization.plan_details.label}"
  end
end
