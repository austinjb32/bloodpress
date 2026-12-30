# frozen_string_literal: true

RSpec.describe Bloodpress::Configuration do
  subject(:configuration) { described_class.new }

  it "starts with the fast, careful choices" do
    expect(configuration).to have_attributes(mode: :server, allow_private_networks: false)
  end

  it "refuses modes that don't exist" do
    expect { configuration.mode = :fast }.to raise_error(Bloodpress::InvalidOptionError)
  end
end
