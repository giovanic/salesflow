# Executa o próximo passo de uma inscrição. Pode rodar mais de uma vez (varredura, retry): o
# Cadences::RunEnrollment trava a inscrição e confere o horário, então o passo sai uma vez.
class RunEnrollmentJob < TenantJob
  queue_as :communications

  def perform(_organization_id, enrollment_id)
    enrollment = CadenceEnrollment.find_by(id: enrollment_id)
    Cadences::RunEnrollment.call(enrollment: enrollment) if enrollment
  end
end
