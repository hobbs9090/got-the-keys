module Api
  module V1
    # Money crosses the API boundary as integer pence (docs/api/v1-spec.md §2),
    # while the database stores whole pounds (asking_price, offer amount,
    # deposits, saved-search price bounds). Convert only here.
    module Money
      module_function

      def to_pence(pounds)
        return nil if pounds.nil?

        (pounds.to_d * 100).round.to_i
      end

      def from_pence(pence)
        return nil if pence.blank?

        value = pence.is_a?(String) ? pence.gsub(/[,\s]/, "") : pence
        (BigDecimal(value.to_s) / 100).round.to_i
      rescue ArgumentError, TypeError
        nil
      end
    end
  end
end
