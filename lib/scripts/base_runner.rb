# frozen_string_literal: true

module Scripts
  # BaseRunner - Shared utilities for CLI script runners
  #
  # Provides colored output, argument parsing helpers, and common patterns
  # for scripts that wrap service objects.
  #
  # Usage:
  #   class MyRunner < Scripts::BaseRunner
  #     def run
  #       print_header("My Script")
  #       # ... do work ...
  #       print_summary(results)
  #     end
  #   end
  #
  class BaseRunner
    COLORS = {
      reset: "\e[0m",
      bold: "\e[1m",
      red: "\e[31m",
      green: "\e[32m",
      yellow: "\e[33m",
      blue: "\e[34m",
      cyan: "\e[36m",
      gray: "\e[90m"
    }.freeze

    attr_reader :args, :options

    def initialize(args = ARGV)
      @args = args.dup
      @options = {}
    end

    def run
      raise NotImplementedError, "Subclasses must implement #run"
    end

    # Class method entry point for rake tasks
    def self.run(args = ARGV)
      new(args).run
    end

    protected

    # Output helpers

    def puts_color(text, *colors)
      puts colorize(text, *colors)
    end

    def colorize(text, *colors)
      return text unless $stdout.tty?

      codes = colors.map { |c| COLORS[c] }.compact.join
      "#{codes}#{text}#{COLORS[:reset]}"
    end

    def print_header(title, width: 70)
      puts
      puts colorize("=" * width, :cyan)
      puts colorize("  #{title}", :bold, :cyan)
      puts colorize("=" * width, :cyan)
      puts
    end

    def print_section(title)
      puts colorize(title, :bold)
    end

    def print_success(message)
      puts "  #{colorize("OK", :green)} #{message}"
    end

    def print_error(message)
      puts "  #{colorize("FAIL", :red)} #{message}"
    end

    def print_skip(message)
      puts "  #{colorize("SKIP", :gray)} #{message}"
    end

    def print_info(message)
      puts colorize(message, :gray)
    end

    def print_kv(key, value)
      puts "#{colorize("#{key}:", :bold)} #{value}"
    end

    # Argument parsing helpers

    def parse_flag(name)
      @args.delete("--#{name}")
    end

    def parse_option(name, default: nil)
      index = @args.index { |a| a.start_with?("--#{name}=") }
      if index
        value = @args.delete_at(index).split("=", 2).last
        return value
      end
      default
    end

    def parse_ids
      ids = []

      @args.reject { |a| a.start_with?("--") }.each do |arg|
        case arg
        when /^(\d+)-(\d+)$/
          # Range: 121-144
          ids.concat(($1.to_i..$2.to_i).to_a)
        when /^[\d,]+$/
          # Comma-separated: 121,122,123
          ids.concat(arg.split(",").map(&:to_i))
        when /^\d+$/
          # Single ID
          ids << arg.to_i
        end
      end

      ids.uniq
    end

    def show_help?
      @args.include?("--help") || @args.include?("-h")
    end

    # Staff user helpers — ops scripts act as a staff operator, not a
    # product-role admin (see docs/conventions/domain/authorization_patterns.md).

    def find_admin_user(email: nil)
      if email
        User.find_by!(email_address: email)
      else
        User.find_by(staff: true)
      end
    end

    def require_admin_user!(email: nil)
      user = find_admin_user(email: email)

      unless user
        puts_color("ERROR: No staff user found. Create one or specify --admin=EMAIL", :red)
        exit 1
      end

      unless user.staff?
        puts_color("ERROR: User #{user.email_address} is not staff", :red)
        exit 1
      end

      user
    end
  end
end
