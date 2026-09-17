require "rails_helper"

# Guards the design tokens in app/assets/stylesheets/theme.scss against contrast regressions
# (WCAG 1.4.3 text 4.5:1, 1.4.11 non-text 3:1, 1.4.6 enhanced 7:1 where we already meet it).
RSpec.describe "Theme colour contrast" do
  THEME_PATH = Rails.root.join("app/assets/stylesheets/theme.scss")

  def tokens_for(theme)
    source = File.read(THEME_PATH)
    block =
      if theme == :dark
        source[/@mixin dark-theme-tokens \{(.*?)\n\}/m, 1]
      else
        source[/^:root \{(.*?)\n\}/m, 1]
      end
    block.scan(/--([\w-]+):\s*([^;]+);/).to_h
  end

  def hex_to_rgb(hex)
    hex = hex.delete("#")
    hex = hex.chars.map { |c| c * 2 }.join if hex.length == 3
    hex.scan(/../).map { |pair| pair.to_i(16) }
  end

  def parse_colour(value, tokens)
    value = value.strip
    value = tokens[value[/var\(--([\w-]+)\)/, 1]] while value.start_with?("var(")
    if (m = value.match(/rgba?\((\d+),\s*(\d+),\s*(\d+)(?:,\s*([\d.]+))?\)/))
      [[m[1].to_i, m[2].to_i, m[3].to_i], (m[4] || 1).to_f]
    else
      [hex_to_rgb(value), 1.0]
    end
  end

  def composite(fg, bg)
    (rgb, alpha) = fg
    rgb.zip(bg).map { |f, b| (f * alpha + b * (1 - alpha)).round }
  end

  def luminance(rgb)
    r, g, b = rgb.map do |c|
      c /= 255.0
      c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055)**2.4
    end
    0.2126 * r + 0.7152 * g + 0.0722 * b
  end

  def ratio(fg_rgb, bg_rgb)
    l1, l2 = [luminance(fg_rgb), luminance(bg_rgb)].sort.reverse
    ((l1 + 0.05) / (l2 + 0.05)).round(2)
  end

  def contrast(tokens, foreground, background, over: nil)
    bg = composite(parse_colour(background, tokens), over || [255, 255, 255])
    fg = composite(parse_colour(foreground, tokens), bg)
    ratio(fg, bg)
  end

  shared_examples "a readable theme" do |theme, page_background|
    let(:tokens) { tokens_for(theme) }
    let(:page) { parse_colour(page_background, tokens).first }

    it "keeps body, heading and muted text at least 7:1 on the page background" do
      %w[color-ink color-heading color-muted].each do |token|
        expect(contrast(tokens, "var(--#{token})", page_background, over: page)).to be >= 7.0, "#{token} (#{theme})"
      end
    end

    it "keeps semantic text tokens at least 4.5:1 on the page background" do
      %w[color-primary color-success color-danger color-field-placeholder].each do |token|
        expect(contrast(tokens, "var(--#{token})", page_background, over: page)).to be >= 4.5, "#{token} (#{theme})"
      end
    end

    it "keeps badge text at least 4.5:1 on its tinted background" do
      {
        "color-accent-text" => "color-accent-soft",
        "color-warning-text" => "color-warning-soft",
        "color-success-text" => "color-success-soft",
        "color-danger" => "color-danger-soft"
      }.each do |text, tint|
        expect(contrast(tokens, "var(--#{text})", "var(--#{tint})", over: page)).to be >= 4.5, "#{text} on #{tint} (#{theme})"
      end
    end

    it "keeps button text at least 4.5:1 on both ends of every button gradient" do
      %w[primary secondary alert].each do |kind|
        %w[start end].each do |stop|
          expect(contrast(tokens, "var(--button-#{kind}-text)", "var(--button-#{kind}-#{stop})", over: page))
            .to be >= 4.5, "button #{kind} #{stop} (#{theme})"
        end
      end
    end

    it "keeps field borders and the focus outline at least 3:1 against the surface" do
      surface = parse_colour("var(--color-field-surface)", tokens).first
      expect(contrast(tokens, "var(--color-field-border)", "var(--color-field-surface)", over: surface)).to be >= 3.0, "field border (#{theme})"
      expect(contrast(tokens, "var(--color-focus-outline)", page_background, over: page)).to be >= 3.0, "focus outline (#{theme})"
    end
  end

  describe "light theme" do
    include_examples "a readable theme", :light, "#ffffff"
  end

  describe "dark theme" do
    include_examples "a readable theme", :dark, "#0d1627"
  end
end
