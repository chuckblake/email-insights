# frozen_string_literal: true

module AppRevision
  COMMIT = if File.exist?(Rails.root.join(".git"))
             `git log --pretty=format:'%h' -n 1 2>/dev/null`.strip.freeze
  elsif File.exist?(Rails.root.join("REVISION"))
             File.read(Rails.root.join("REVISION")).strip[0..6].freeze
  else
             "unknown"
  end

  COMMIT_TIME = if File.exist?(Rails.root.join(".git"))
                  Time.parse(`git log -1 --format=%ci 2>/dev/null`.strip).freeze rescue nil
  end

  BOOT_TIME = Time.current.freeze
end
