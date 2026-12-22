# Chapter 1 Weather Atmosphere Toolkit 1.0.1

Author: RastalR. Local copy installed from weather-atmosphere-toolkit-1.0.1.zip.

Official download: https://rastalr.itch.io/godot-4-weather-atmosphere-toolkit

Install the archive's addons/weather_atmosphere directory at the project's addons/weather_atmosphere path, keeping its license. Open the project in Godot to import global classes. The vendor files are intentionally excluded from Git because their source redistribution is restricted. Each collaborator should obtain their own copy; a compiled game can include the integrated assets.

SnowWeatherController uses the real toolkit controller and copies of Gentle Snow, Heavy Snow and Blizzard presets. The game chooses 5 tuned scene profiles using its existing town/pass/blizzard logic. The toolkit owns profile interpolation and gust sampling. The game's existing 3 snow layers, ground drift, shelter clipping, indoor wind attenuation, foot-contact stamps and fast footprint burial render the result. The host's day/night and lightning/wood gameplay stay in charge; the toolkit does not instantiate a second set of emitters, lightning, or lighting.

No addon is required for the fallback path: if the addon is absent, native weather is used. The scene export property use_weather_toolkit can also disable the integration before running. For a compiled game that uses the add-on, include addons/weather_atmosphere/core and presets when exporting selected resources; export-all already includes them.
