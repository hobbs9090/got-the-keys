# frozen_string_literal: true

require "nokogiri"

module Accessibility
  # Fast, browser-free accessibility checks on rendered HTML. It complements (does not replace) axe-core:
  # duplicate ids, unlabelled form controls, heading order, landmarks, empty link/button names, images
  # without alt, iframes without title, positive tabindex, aria-hidden containers with focusable content,
  # invalid aria-selected usage, tables without captions or header scope, and missing skip links.
  class HtmlLint
    FOCUSABLE = "a[href], button, input:not([type=hidden]), select, textarea, [tabindex]"
    Result = Struct.new(:path, :title, :issues, keyword_init: true)

    def self.check(html, path: "")
      new(html, path:).run
    end

    def initialize(html, path: "")
      @doc = Nokogiri::HTML(html)
      @path = path
      @issues = []
    end

    def run
      check_duplicate_ids
      check_form_labels
      check_images
      check_link_and_button_names
      check_headings
      check_landmarks
      check_iframes
      check_tabindex
      check_aria_hidden_focusables
      check_aria_selected
      check_tables
      check_skip_link
      check_lang
      Result.new(path: @path, title: @doc.at("title")&.text&.strip, issues: @issues)
    end

    private

    attr_reader :doc

    def check_duplicate_ids
      duplicates = doc.css("[id]").map { |element| element["id"] }.tally.select { |_, count| count > 1 }
      @issues << "duplicate ids: #{duplicates.keys.first(8).join(', ')}" if duplicates.any?
    end

    def check_form_labels
      doc.css("input:not([type=hidden]):not([type=submit]):not([type=button]):not([type=reset]), select, textarea").each do |field|
        id = field["id"]
        labelled = (id.present? && doc.at("label[for='#{id}']")) || field.ancestors("label").any? ||
                   field["aria-label"] || field["aria-labelledby"] || field["title"]
        @issues << "unlabelled field #{field.name}[name=#{field['name']}]" unless labelled
      end
    end

    def check_images
      doc.css("img").each do |image|
        @issues << "img without alt attribute: #{image['src'].to_s[0, 60]}" unless image.has_attribute?("alt")
      end
    end

    def check_link_and_button_names
      doc.css("a[href]").each do |link|
        # A duplicate image link deliberately hidden from AT and the tab order is not an empty-name defect.
        next if link["aria-hidden"] == "true" && link["tabindex"] == "-1"

        name = accessible_name(link)
        @issues << "link with no accessible name href=#{link['href'].to_s[0, 50]}" if name.empty?
      end

      doc.css("button, input[type=submit], input[type=button]").each do |button|
        name = accessible_name(button) + button["value"].to_s
        @issues << "button with no accessible name: #{button.to_html[0, 80]}" if name.strip.empty?
      end
    end

    def accessible_name(element)
      [
        element.text.strip,
        element["aria-label"].to_s,
        element.css("img").map { |image| image["alt"].to_s }.join,
        element["title"].to_s,
        (element["aria-labelledby"].to_s.split.map { |id| doc.at("##{id}")&.text.to_s }.join)
      ].join.strip
    end

    def check_headings
      levels = doc.css("h1, h2, h3, h4, h5, h6").map { |heading| heading.name[1].to_i }
      h1_count = doc.css("h1").size
      @issues << "h1 count=#{h1_count}" if h1_count != 1
      levels.each_cons(2) do |current, following|
        if following > current + 1
          @issues << "heading level skip h#{current} -> h#{following}"
          break
        end
      end
    end

    def check_landmarks
      mains = doc.css("main, [role=main]").size
      @issues << "main landmarks=#{mains}" if mains != 1

      navs = doc.css("nav")
      unnamed = navs.reject { |nav| nav["aria-label"] || nav["aria-labelledby"] }
      @issues << "#{unnamed.size} of #{navs.size} nav landmarks unnamed" if navs.size > 1 && unnamed.any?
    end

    def check_iframes
      doc.css("iframe").each { |frame| @issues << "iframe without title" unless frame["title"] }
    end

    def check_tabindex
      doc.css("[tabindex]").each do |element|
        @issues << "positive tabindex #{element['tabindex']}" if element["tabindex"].to_i.positive?
      end
    end

    def check_aria_hidden_focusables
      doc.css("[aria-hidden=true]").each do |container|
        next if container.has_attribute?("hidden") || container.has_attribute?("inert")

        focusable = container.css(FOCUSABLE).reject { |element| element["tabindex"] == "-1" || element["disabled"] }
        next if focusable.empty?

        @issues << "aria-hidden container has #{focusable.size} focusable descendants (#{container.name}.#{container['class'].to_s[0, 30]})"
      end
    end

    def check_aria_selected
      doc.css("[aria-selected]").each do |element|
        next if %w[tab option row gridcell treeitem].include?(element["role"])

        @issues << "aria-selected on #{element.name} without a selectable role"
        break
      end
    end

    def check_tables
      doc.css("table").each do |table|
        unless table.at("caption") || table["aria-label"] || table["aria-labelledby"]
          @issues << "table without caption or accessible name"
        end
        @issues << "table headers without scope" if table.css("th").any? && table.css("th[scope]").empty?
      end
    end

    def check_skip_link
      @issues << "no skip link" if doc.css("a.skip-link, a[href='#main-content'], a[href='#admin-main-content']").empty?
    end

    def check_lang
      lang = doc.at("html")&.[]("lang").to_s
      @issues << "html lang=#{lang.inspect}" unless lang.match?(/\A[a-z]{2,3}(-[A-Za-z0-9]+)*\z/)
    end
  end
end
