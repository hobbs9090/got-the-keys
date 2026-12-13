require "rails_helper"

RSpec.describe Api::V1::Money do
  it "converts whole pounds to pence" do
    expect(described_class.to_pence(475_000)).to eq(47_500_000)
    expect(described_class.to_pence(nil)).to be_nil
  end

  it "converts pence to whole pounds, rounding stray pence" do
    expect(described_class.from_pence(47_500_000)).to eq(475_000)
    expect(described_class.from_pence("47,500,049")).to eq(475_000)
    expect(described_class.from_pence("47500050")).to eq(475_001)
  end

  it "returns nil for blank or non-numeric input" do
    expect(described_class.from_pence("")).to be_nil
    expect(described_class.from_pence("abc")).to be_nil
  end
end
