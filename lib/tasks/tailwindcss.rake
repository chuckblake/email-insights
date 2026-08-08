# frozen_string_literal: true

namespace :tailwindcss do
  desc "Build admin.css using Tailwind CSS"
  task :build_admin do
    require "tailwindcss/commands"

    input = Rails.root.join("app/assets/tailwind/admin.css")
    output = Rails.root.join("app/assets/builds/admin.css")

    executable = Tailwindcss::Commands.compile_command.first

    command = [
      executable,
      "-i", input.to_s,
      "-o", output.to_s,
      "--minify"
    ]

    puts "Building admin.css..."
    system(*command, exception: true)
    puts "Built #{output}"
  end

  desc "Watch admin.css for changes using Tailwind CSS"
  task :watch_admin do
    require "tailwindcss/commands"

    input = Rails.root.join("app/assets/tailwind/admin.css")
    output = Rails.root.join("app/assets/builds/admin.css")

    executable = Tailwindcss::Commands.compile_command.first

    command = [
      executable,
      "-i", input.to_s,
      "-o", output.to_s,
      "-w"
    ]

    puts "Watching admin.css..."
    system(*command, exception: true)
  end
end

# Hook into the main tailwindcss:build task so assets:precompile builds both stylesheets.
Rake::Task["tailwindcss:build"].enhance do
  Rake::Task["tailwindcss:build_admin"].invoke
end
