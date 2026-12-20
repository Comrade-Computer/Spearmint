defmodule Spearmint.MixProject do
  use Mix.Project

  @version "0.0.0"

  def project do
    [
      app: :spearmint,
      name: "Spearmint",
      version: @version,
      elixir: "~> 1.20",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      aliases: ["spearmint.demos.collision": "run -e Spearmint.Example.CollisionDemo.show()"],
      test_coverage: [tool: ExCoveralls],
      dialyzer: [
        # Mapset opaqueness issue presents in server.ex
        flags: [:no_opaque]
      ],
      description: description(),
      package: package(),

      # This has performance impact during test, but allows for tests to create additional modules with protocol implementations.
      consolidate_protocols: Mix.env() != :test,
      elixirc_paths: elixirc_paths(Mix.env())
    ]
  end

  defp elixirc_paths(env) do
    case env do
      :test -> ["lib", "test/examples"]
      _ -> ["lib"]
    end
  end

  def cli do
    [
      preferred_envs: [
        "spearmint.demos.collision": :test,
        "coveralls.detail": :test,
        "coveralls.html": :test,
        "coveralls.json": :test,
        "coveralls.lcov": :test,
        "coveralls.xml": :test,
        coveralls: :test
      ]
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false, warn_if_outdated: true},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false, warn_if_outdated: true},
      {:elixir_uuid, "~> 1.2", warn_if_outdated: true},
      {:ex_doc, "~> 0.40.3", only: :dev, runtime: false, warn_if_outdated: true},
      {:excoveralls, "~> 0.18", only: :test, warn_if_outdated: true},
      {:beam_file, "~> 0.6.4", only: [:dev, :test], runtime: false, warn_if_outdated: true}
    ]
  end

  defp package do
    [
      maintainers: ["Aaron Schmidlkofer"],
      licenses: ["Apache-2.0"],
      links: %{{"GitHub", "https://github.com/Comrade-Computer/Spearmint"}}
    ]
  end

  def application do
    [
      extra_applications: [:logger, :runtime_tools]
    ]
  end

  def description do
    """
    Spearmint is an Entity Component System (ECS) library for Elixir
    It is a fork of ECSpanse. The code has been modified to bring frame based simulation instead of time based simulation

    The goal is to eventually support:
     - Parallel execution of multiple ECS simulations in a single BEAM instance
    """
  end
end
