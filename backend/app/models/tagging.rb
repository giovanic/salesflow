class Tagging < ApplicationRecord
  acts_as_tenant :organization

  belongs_to :tag
  belongs_to :taggable, polymorphic: true
end
