module RegistrationGate
  RULES_VERSION = "2026-12-01".freeze
  VALID_FOR = 30.minutes

  private

  def confirm_registration_gate
    session[:registration_gate] = { "confirmed_at" => Time.current.to_i, "rules_version" => RULES_VERSION }
  end

  def registration_gate_attributes
    gate = session[:registration_gate]
    return unless gate.is_a?(Hash) && gate["rules_version"] == RULES_VERSION
    return unless gate["confirmed_at"].is_a?(Integer)

    confirmed_at = Time.zone.at(gate["confirmed_at"])
    now = Time.current
    return unless confirmed_at.between?(now - VALID_FOR, now)

    { age_confirmed_at: confirmed_at, rules_accepted_at: confirmed_at, rules_version: RULES_VERSION }
  end
end
