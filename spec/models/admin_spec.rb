require "rails_helper"

RSpec.describe Admin do
  it "rejects a second admin with the same email in a different case" do
    FactoryBot.create(:admin, email: "ops@gotthekeys.test")
    duplicate = FactoryBot.build(:admin, email: "OPS@gotthekeys.test")

    expect(duplicate).not_to be_valid
    expect(duplicate.errors[:email]).to be_present
  end

  it "enforces uniqueness at the database level too" do
    FactoryBot.create(:admin, email: "ops@gotthekeys.test")
    duplicate = FactoryBot.build(:admin, email: "ops@gotthekeys.test")

    expect { duplicate.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "requires an email" do
    expect(FactoryBot.build(:admin, email: "")).not_to be_valid
  end
end
