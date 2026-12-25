# Changelog

## [0.6.0](https://github.com/avante-corp/avante.nvim/compare/v0.5.0...v0.6.0) (2026-12-25)


### ⚠ BREAKING CHANGES

* **providers:** remove hardcoded generation defaults and update API routing
* drop rarely used input/selector provider switching and deprecated dressing
* **AvanteModels:** convert [timeout] to --timeout [timeout]
* **acp:** persist and restore sessions from agent directly

### Features

* **/usage:** add new slash command /usage ([90b8328](https://github.com/avante-corp/avante.nvim/commit/90b8328bace30cf02042a10ec2ddafbd047414b8))
* **acp_providers:** add mistral-vibe ([44d3238](https://github.com/avante-corp/avante.nvim/commit/44d32382331056a421929102e2569127038381d3))
* **acp:** add AtomCode to the default ACP providers ([#3473](https://github.com/avante-corp/avante.nvim/issues/3473)) ([863b839](https://github.com/avante-corp/avante.nvim/commit/863b839745add101076d69c6d0cd1d725bd9bee0))
* **acp:** add hermes acp provider ([e30d131](https://github.com/avante-corp/avante.nvim/commit/e30d13172f6ecabde479adf5ad22fc346f6d4d17))
* **acp:** add Kit provider preset ([#3491](https://github.com/avante-corp/avante.nvim/issues/3491)) ([8b5e321](https://github.com/avante-corp/avante.nvim/commit/8b5e32181aa7ecf3e05203a0505c476b6df80c67))
* **acp:** add pi-acp provider ([b922378](https://github.com/avante-corp/avante.nvim/commit/b9223788076a0eb4254184231ae8214066d3ad6e))
* **acp:** add Rovo provider ([4e416b4](https://github.com/avante-corp/avante.nvim/commit/4e416b4762789ca43c46eff52cdc4132ef2374e1))
* add markdown ft to Avante container ([74216b0](https://github.com/avante-corp/avante.nvim/commit/74216b091263bd9bb4d9d0c9b74094ba21d83891))
* add opt-in token usage display ([0c68f6e](https://github.com/avante-corp/avante.nvim/commit/0c68f6e71e6b19875a581f90a2cd07359a569026))
* **api:** expose and reuse is_acp_provider ([4d18d58](https://github.com/avante-corp/avante.nvim/commit/4d18d589a759634f1d44a3b7cda6551f5d800052))
* **AvanteModels:** add ability to disable caching ([3604e8f](https://github.com/avante-corp/avante.nvim/commit/3604e8f90901a96c38bd2a01b32b28dd3f14fa06))
* **AvanteModels:** convert [timeout] to --timeout [timeout]  ([18f470e](https://github.com/avante-corp/avante.nvim/commit/18f470efbdb29e225da9ae76b52f82e260c1b7ad))
* **AvanteModels:** rewrite parser via cmdparse ([0d4278b](https://github.com/avante-corp/avante.nvim/commit/0d4278bb5011ab6511ce6a34bcb8fc614b43c5e3))
* **Avante:** set ft=Avante options in its own file ([9fd188c](https://github.com/avante-corp/avante.nvim/commit/9fd188c5a037cf338b270387151702f0538c6bf1))
* change prompt input to leverage markdown folds ([9794016](https://github.com/avante-corp/avante.nvim/commit/979401670dbdc638768b20302295946b07e981ca))
* **claude:** support Pro and Max subscriptions via Rig Cloak ([019bf0d](https://github.com/avante-corp/avante.nvim/commit/019bf0dd2872e513c58cbb3cc2adb3b9708f8e7c))
* config.windows.wrap is removed ([501b426](https://github.com/avante-corp/avante.nvim/commit/501b426c327c9986d9141afbbeed6a3a789d336b))
* **contrib/avante:** support -h/--help ([8fb43d6](https://github.com/avante-corp/avante.nvim/commit/8fb43d62df73bb1a69f4d2799d75a6eac54c0c1d))
* **copilot:** refactor subscription authentication with Rig ([d87fe12](https://github.com/avante-corp/avante.nvim/commit/d87fe12a45daf3e26669c9220311c68a826e85a1))
* dont override foldcolumn config for "Avante" type ([786f1c8](https://github.com/avante-corp/avante.nvim/commit/786f1c858df3e2f19395ad3c7f30a2443328568f))
* **history:** persist LLM request settings for each turn ([45a8727](https://github.com/avante-corp/avante.nvim/commit/45a872744344dedbf36b0050c6d90f9bf0a6a890))
* **history:** restore latest turn settings when loading sessions ([233c8cd](https://github.com/avante-corp/avante.nvim/commit/233c8cd7020ec2f1e1863ce08f5f3346345bfc5f))
* **history:** save system prompt and project rule snapshots ([822c0b4](https://github.com/avante-corp/avante.nvim/commit/822c0b48347d5ba8f55d075edaf7633562536240))
* **llm:** send attached images as image content ([cefa4df](https://github.com/avante-corp/avante.nvim/commit/cefa4df293c1c313689cad13774d106891b7dc21))
* map common generation parameters to Rig options ([597bac5](https://github.com/avante-corp/avante.nvim/commit/597bac537ffd46c27a1e77ba58001c7f044dc2f8))
* notify about unsupported provider generation settings ([a8caadc](https://github.com/avante-corp/avante.nvim/commit/a8caadcd2b9a3f159de6ea3c153259ed2f1ab1b3))
* **openai:** support ChatGPT subscriptions via Rig OAuth ([137e662](https://github.com/avante-corp/avante.nvim/commit/137e662e2b388f4e44a443b0c70528fbe230f3d2))
* **providers:** add nodecode provider preset ([8645fb0](https://github.com/avante-corp/avante.nvim/commit/8645fb0679b794bdbf95004dc2ad6c69d650d02d))
* **providers:** add rapid-mlx local provider preset ([#3499](https://github.com/avante-corp/avante.nvim/issues/3499)) ([d0db616](https://github.com/avante-corp/avante.nvim/commit/d0db61687f5f16f596aa91916ec6ebf3398d75a8))
* **providers:** resolve inherited configuration recursively to support cascading inheritance ([24b534b](https://github.com/avante-corp/avante.nvim/commit/24b534bccbcfe5311c07cb0c76e50b0340877272))
* **resume:** now accepts a session id ([9307cb9](https://github.com/avante-corp/avante.nvim/commit/9307cb9846d421649d9c8ff27f921ce1aa53324a))
* **Selector:** add default_query to Selector abstraction ([676bf02](https://github.com/avante-corp/avante.nvim/commit/676bf021f02efe9bae3c28023536f72b771d7183))
* **sidebar:** mark the reply buffer busy while generating ([#3497](https://github.com/avante-corp/avante.nvim/issues/3497)) ([2e0af28](https://github.com/avante-corp/avante.nvim/commit/2e0af286bcf884d82ea301662d9c3924438009a0))
* small speedup load module only when required ([37ecae1](https://github.com/avante-corp/avante.nvim/commit/37ecae1517e931af91830551b0eeb678960fe3b4))
* **suggestion:** support dynamic providers for ACP chats ([60093c5](https://github.com/avante-corp/avante.nvim/commit/60093c5e1fb103de1145d00a462d3cefcfcc147a))
* **ux:** drag and drop filenames are added to context ([5cad32e](https://github.com/avante-corp/avante.nvim/commit/5cad32e3c0cfa52c8483d5a16cf0fa55f5d8e137))
* **web_search:** add Keenable engine (works without an API key) ([36c160c](https://github.com/avante-corp/avante.nvim/commit/36c160cc239638110239636c2569c6aca8c5d50b))
* **web_search:** add optional Context.dev engine ([#3463](https://github.com/avante-corp/avante.nvim/issues/3463)) ([f231cfd](https://github.com/avante-corp/avante.nvim/commit/f231cfdc7769624e25781787a2924ce6bae558ee))
* **web_search:** add Outcrawl search engine ([a9b9c79](https://github.com/avante-corp/avante.nvim/commit/a9b9c79ed62a74ab24e5c0db788c9a128107a475))
* **web_search:** add Sofya search engine ([3615ff1](https://github.com/avante-corp/avante.nvim/commit/3615ff1a1a8d3640d126bb8f22ed4da0b70103a5))
* **web_search:** add SpecStream search engine ([487563d](https://github.com/avante-corp/avante.nvim/commit/487563d751570f7bbb6ff3683183772d51a0eab4))
* **web-search:** add optional Parallel Search tool ([#3234](https://github.com/avante-corp/avante.nvim/issues/3234)) ([558593a](https://github.com/avante-corp/avante.nvim/commit/558593a68f404ae3b9801d636c510acb0ce569cd))


### Bug Fixes

* **acp:** disable prompt logging and history keymaps ([407285f](https://github.com/avante-corp/avante.nvim/commit/407285f5b12a748a11334f58a8b6e1b47f61a494))
* **acp:** keep mode between provider and model in sidebar header ([#3464](https://github.com/avante-corp/avante.nvim/issues/3464)) ([d91a27e](https://github.com/avante-corp/avante.nvim/commit/d91a27e1ed64bbdf465ed9d58a84fefd77f41d9f))
* **acp:** send selected code and edit prompt for inline edit ([#3456](https://github.com/avante-corp/avante.nvim/issues/3456)) ([d8f04b9](https://github.com/avante-corp/avante.nvim/commit/d8f04b9f36147e77e12c717375c9a170bde6271d))
* **acp:** store tool results as user messages ([ac46b7e](https://github.com/avante-corp/avante.nvim/commit/ac46b7e2130318a0f7ca18ac624f88dceecd3cb9))
* **Avante:** fillchars and winbar are set later ([7094c3d](https://github.com/avante-corp/avante.nvim/commit/7094c3d7eb7d667572149f52179444fa71fc6ab8))
* **AvanteInput:** restore hidden line numbers by default ([7a321df](https://github.com/avante-corp/avante.nvim/commit/7a321dfced8fe086eb6325caf3d0084022534629))
* CI typecheck warning and outdated binary-file test expectations ([e15e6f3](https://github.com/avante-corp/avante.nvim/commit/e15e6f30b687a0226a6b7b9b792944ba5340e650))
* **ci:** align build toolchains and dependency paths ([188b793](https://github.com/avante-corp/avante.nvim/commit/188b793c264285ee147c74db14a9f78a22ca7b8f))
* **ci:** don't prerelease ([6f14be1](https://github.com/avante-corp/avante.nvim/commit/6f14be178140e98ea84e0899f86127d2613690fe))
* **ci:** fix macOS architecture and Lua runtime ([bbddb5a](https://github.com/avante-corp/avante.nvim/commit/bbddb5aaac78cf6dee7b4ca313c75ecea69a131b))
* **ci:** install RAG dependencies from uv.lock ([#3478](https://github.com/avante-corp/avante.nvim/issues/3478)) ([2dc6bed](https://github.com/avante-corp/avante.nvim/commit/2dc6bedf2e837f58e6294a5f7f52d4a2fbcdb37f))
* **ci:** refresh Rust 1.99.0 toolchain action pin ([59a1a08](https://github.com/avante-corp/avante.nvim/commit/59a1a084f7c205161366167942a720894898df45))
* **copilot:** explain how to resolve missing session tokens ([adf172c](https://github.com/avante-corp/avante.nvim/commit/adf172c2f93df08f0de00151c87ef23209f356c3))
* **curl:** validate requests and enforce timeout cleanup ([#3460](https://github.com/avante-corp/avante.nvim/issues/3460)) ([1906960](https://github.com/avante-corp/avante.nvim/commit/19069600fc46464d87e26056693d706493e90ec9))
* decouple auto suggestions from ACP chat providers ([3734fdd](https://github.com/avante-corp/avante.nvim/commit/3734fdd22eab13deed632428ef45a3e9f9802227))
* discard cleared chat sessions ([99fb428](https://github.com/avante-corp/avante.nvim/commit/99fb4286810b4528636a9e87a3f3128dab340ec7))
* **history:** refresh file contents after the latest edit ([10f31fe](https://github.com/avante-corp/avante.nvim/commit/10f31fe72a80f5e29789076b5c8bbd256bc63dc6))
* **history:** skip restoring removed providers ([485b05a](https://github.com/avante-corp/avante.nvim/commit/485b05abb71442906a11b21d608e13e942a64c31))
* improve system prompts and tool definitions ([993fb91](https://github.com/avante-corp/avante.nvim/commit/993fb91f84bf59eaaf82da36ffb90b6575bf468f))
* **lint:** fix luacheck warning ([25ba689](https://github.com/avante-corp/avante.nvim/commit/25ba6894784138c9ab05564a49d86885b840953b))
* **llm_tools:** handle optional scope and command errors in git_diff ([c4b22e9](https://github.com/avante-corp/avante.nvim/commit/c4b22e95ce6fe3b76cef1bd7bc196a8f36543be3))
* **llm:** improve provider error and rate-limit handling ([feb10ad](https://github.com/avante-corp/avante.nvim/commit/feb10ad1e476afa0f0be329a95c9e9df6764c906))
* **llm:** keep the cancel notice out of the response stream ([#3470](https://github.com/avante-corp/avante.nvim/issues/3470)) ([c20875d](https://github.com/avante-corp/avante.nvim/commit/c20875d8c2698de8c78d1857653e3c798e5c0d38))
* **llm:** preserve aborted and cancelled stop semantics ([5a59b2f](https://github.com/avante-corp/avante.nvim/commit/5a59b2f39992d2757682f9adc9558784eba1cbb9))
* **llm:** retain completed text when a stream is interrupted ([81189eb](https://github.com/avante-corp/avante.nvim/commit/81189ebc69c6806cca40364f25151fcd6d96a098))
* **llm:** skip binary files instead of crashing the prompt render ([1939b07](https://github.com/avante-corp/avante.nvim/commit/1939b078d267f01ec6284e05c6fe47614968fcf0))
* more robust error handling ([632b6fa](https://github.com/avante-corp/avante.nvim/commit/632b6fa06790a37f11f8dbe400d0f4ef880ebd2f))
* **openai:** enable previous response IDs by default ([2a188e7](https://github.com/avante-corp/avante.nvim/commit/2a188e7d00031dafcd4d834b7c560f54b58754d3))
* **openai:** keep ChatGPT session IDs stable across turns ([902312a](https://github.com/avante-corp/avante.nvim/commit/902312a1574b9e8273b4a5421a0633c9a0722511))
* **openai:** reuse authentication state across requests ([049d744](https://github.com/avante-corp/avante.nvim/commit/049d744806cfd4b4fe0105e0432fcc67a026b318))
* pass a List to writefile() for Neovim &lt; 0.12.3 ([#3462](https://github.com/avante-corp/avante.nvim/issues/3462)) ([33e91e4](https://github.com/avante-corp/avante.nvim/commit/33e91e47cf4d4b7163b7e801260130c83c90ab8d)), closes [#3459](https://github.com/avante-corp/avante.nvim/issues/3459)
* replace deprecated vim.highlight.range with vim.hl.range ([e00f5cd](https://github.com/avante-corp/avante.nvim/commit/e00f5cd718bcc02642b4f6cf72468772424d8595))
* **sidebar:** fix LaTeX inline formula rendering ([2a863f9](https://github.com/avante-corp/avante.nvim/commit/2a863f967289242e5b2d09036878d0bb6d600bd0))
* **sidebar:** fix slow closing regression caused by repeated highlighting initialization ([d84c167](https://github.com/avante-corp/avante.nvim/commit/d84c167947e53db77c61831567dd2871b04f666d))
* **sidebar:** keep active request's chat when reopening while generating ([2380b4d](https://github.com/avante-corp/avante.nvim/commit/2380b4dee313ae5e35b65066e4d42eabbd204da0))
* **sidebar:** keep each instance on its own chat ([82409da](https://github.com/avante-corp/avante.nvim/commit/82409da3b03e394542b750b9d18aa4c0d4f20acf))
* **sidebar:** keep the shown chat when the sidebar re-renders ([#3472](https://github.com/avante-corp/avante.nvim/issues/3472)) ([1e8a205](https://github.com/avante-corp/avante.nvim/commit/1e8a205a9fc71927654b66b000d4cbb4cc5b2147))
* **sidebar:** normalize LaTeX display math delimiters ([2e72f84](https://github.com/avante-corp/avante.nvim/commit/2e72f84356a57790a02f4c08631b3064aff9568e))
* **sidebar:** preserve complete prompts for retry and edit ([#3495](https://github.com/avante-corp/avante.nvim/issues/3495)) ([ffebfbd](https://github.com/avante-corp/avante.nvim/commit/ffebfbdca26e24de2bae1b6207777e0d92a20c4d))
* switch directly to exact provider names ([e4ef0f2](https://github.com/avante-corp/avante.nvim/commit/e4ef0f2bfef3ddf7f5d92443a257350718b43dd3))
* **tools:** disable web search by default ([#3461](https://github.com/avante-corp/avante.nvim/issues/3461)) ([5117cf4](https://github.com/avante-corp/avante.nvim/commit/5117cf48436d1bc4b73cc699af0e019bedf28659))
* **tools:** enable Keenable web search by default ([#3469](https://github.com/avante-corp/avante.nvim/issues/3469)) ([f506130](https://github.com/avante-corp/avante.nvim/commit/f5061303cf6f4681520e4ff15420b052f514d8d8))
* **web_search:** read the SpecStream reply from its data envelope ([a079707](https://github.com/avante-corp/avante.nvim/commit/a0797079bac302e396c0656882ffa0fb6dc00838))
* **web_search:** truncate Keenable snippet by characters; drop Keenable test ([bae8362](https://github.com/avante-corp/avante.nvim/commit/bae8362765a17df1865cab53d4d85a11a0019da4))
* **web-search:** use curl for requests and proxy support ([b2d98eb](https://github.com/avante-corp/avante.nvim/commit/b2d98ebd71ae3314c3319ab22539ea41fef16c61))


### Performance Improvements

* **tokens:** count fallback words -- 99.97% fewer allocated bytes ([8cc5ae8](https://github.com/avante-corp/avante.nvim/commit/8cc5ae87ffb259b032d95dd57dd38196252fb19c))


### Code Refactoring

* **acp:** persist and restore sessions from agent directly ([7fed9d1](https://github.com/avante-corp/avante.nvim/commit/7fed9d1538af51fa8fb0fc7a0a21da7287595b1d))
* drop rarely used input/selector provider switching and deprecated dressing ([5ecf022](https://github.com/avante-corp/avante.nvim/commit/5ecf02259072ad6ad16e5fa7213a2bca2717a537))
* **providers:** remove hardcoded generation defaults and update API routing ([6ac5ace](https://github.com/avante-corp/avante.nvim/commit/6ac5acefe0b90cf2345490b746b2e58b3e434b3f))

## [0.5.0](https://github.com/avante-corp/avante.nvim/compare/v0.5.0...v0.5.0) (2026-10-31)


### ⚠ BREAKING CHANGES

* dont include out of cwd templates
* **rag:** change default folder from /tmp to $XDG_STATE_HOME
* **rag:** dont read log level from env
* **rag:** dont read port from env anymore
* change default header to show current model
* replace plenary.curl with vim.net for web_search
* rename rag-service -> avante-rag-service
* select models for current provider only
* better respect of XDG standard
* deprecate dressing.nvim input provider
* move some of the sidebar setup code to ftplugin/
* bump required neovim from 0.10 to 0.11
* use vim.ui.select for AvanteSwitchProvider ([#2935](https://github.com/avante-corp/avante.nvim/issues/2935))

### Features

* **acp:** add :Avante acp sessions to list and resume agent sessions ([99ee143](https://github.com/avante-corp/avante.nvim/commit/99ee14397d2106e7ec6494dc579797127d3367e3))
* **acp:** support mcp_servers in acp_providers config ([#2883](https://github.com/avante-corp/avante.nvim/issues/2883)) ([148998b](https://github.com/avante-corp/avante.nvim/commit/148998b1dbe42ac75702bd50645c365d981f4c04))
* add cerebras provider ([c1eb391](https://github.com/avante-corp/avante.nvim/commit/c1eb391d59e45255434e6acf2106437b8cf45774))
* add contrib/avante ([317a16d](https://github.com/avante-corp/avante.nvim/commit/317a16d44f964863ef0dcb47474a06dd8ed3d52a))
* add deepseek provider ([d6ccb3a](https://github.com/avante-corp/avante.nvim/commit/d6ccb3a295776aee587df287552dcdd2b87fdafc))
* add logging to file ([#2947](https://github.com/avante-corp/avante.nvim/issues/2947)) ([6c00a52](https://github.com/avante-corp/avante.nvim/commit/6c00a52cb487bb18ea2413dc95a835c7c91db912))
* Add mapping to delete avante history via fzf-lua ([#2869](https://github.com/avante-corp/avante.nvim/issues/2869)) ([a9a558d](https://github.com/avante-corp/avante.nvim/commit/a9a558d1e21667eedde6ec9c9459f7152cd9e916))
* Add mapping to delete avante history via snacks.nvim ([#2868](https://github.com/avante-corp/avante.nvim/issues/2868)) ([92f972a](https://github.com/avante-corp/avante.nvim/commit/92f972a413b76ad1969bfdbd4719c63306deca4b))
* Add mapping to delete avante history via telescope.nvim ([#2867](https://github.com/avante-corp/avante.nvim/issues/2867)) ([08977a4](https://github.com/avante-corp/avante.nvim/commit/08977a401f0a2748a3acb9f4a8e6b94d7a22206b))
* add model name to sidebar ([#2914](https://github.com/avante-corp/avante.nvim/issues/2914)) ([865cee5](https://github.com/avante-corp/avante.nvim/commit/865cee5f80db8b7959592f23f174acac36f8be8d))
* add openrouter provider ([d026d86](https://github.com/avante-corp/avante.nvim/commit/d026d86667abb3b1c022408032800ad9415f2109))
* Add support for Claude Code Subscriptions ([#2909](https://github.com/avante-corp/avante.nvim/issues/2909)) ([2159c0c](https://github.com/avante-corp/avante.nvim/commit/2159c0c75c2887cc6bcb43020be31337316547cf))
* Add support for gpt 6 model family ([8e54c3f](https://github.com/avante-corp/avante.nvim/commit/8e54c3f15f262c5c423c21f83d8675781d909254))
* add top-level mistral provider ([#2932](https://github.com/avante-corp/avante.nvim/issues/2932)) ([fde9a52](https://github.com/avante-corp/avante.nvim/commit/fde9a524457d17661618678f085649d4e8d3fd6f))
* added /model command ([44af014](https://github.com/avante-corp/avante.nvim/commit/44af014b48dba2fb21f2bdb0b1cb689046e6efc8))
* adding timeout override in list_models ([3905a42](https://github.com/avante-corp/avante.nvim/commit/3905a421e7d33325027debc6fb9aadf5654a4fde))
* allow to override timeout when listing models ([e474fc0](https://github.com/avante-corp/avante.nvim/commit/e474fc041fd86126d455d4b564c80a85e5c48ef5))
* **AvanteBuild:** accept a --version flag ([303b06b](https://github.com/avante-corp/avante.nvim/commit/303b06b7a3895cb5e2e09f3e0aeff93251cd14a7))
* **AvanteBuild:** catch download errors ([534b396](https://github.com/avante-corp/avante.nvim/commit/534b396c88bdde37bac32e8f5dd1f0bf3e9cfa6a))
* **AvanteSwitchProvider:** accepter filters ([1edd5e5](https://github.com/avante-corp/avante.nvim/commit/1edd5e5bfc0b3c1bfe7f1001888729df2ac359cc))
* **bedrock:** support Bedrock API key (bearer token) auth ([f6732cd](https://github.com/avante-corp/avante.nvim/commit/f6732cdeb3c79544f9f076dd04a865da51fec533)), closes [#2479](https://github.com/avante-corp/avante.nvim/issues/2479)
* better respect of XDG standard  ([ccfb182](https://github.com/avante-corp/avante.nvim/commit/ccfb182aa59646b50d972307400251db6b2c8e47))
* bump required neovim from 0.10 to 0.11 ([4ece2d2](https://github.com/avante-corp/avante.nvim/commit/4ece2d267d0f099f41fa9ed227dc7b7307ceb61c))
* bump required neovim version to &gt; 0.12 ([76cda3f](https://github.com/avante-corp/avante.nvim/commit/76cda3f6c76682a6ee19a28ec7dee9080a6fb1c4))
* bumped default python from 3.11 to 3.14 ([3ac2008](https://github.com/avante-corp/avante.nvim/commit/3ac20089ea575e882ebaf45362a54981c513728c))
* change default header to show current model ([34fefab](https://github.com/avante-corp/avante.nvim/commit/34fefab79ac2bcf8430f40eca278f6ce55eea62a))
* **config:** add option `allow_access_to_git_ignored_files` ([#2882](https://github.com/avante-corp/avante.nvim/issues/2882)) ([5cad31d](https://github.com/avante-corp/avante.nvim/commit/5cad31db07a06c83f8ab1067290edf6b27853353))
* deprecate dressing.nvim input provider ([63c2062](https://github.com/avante-corp/avante.nvim/commit/63c2062b0e8431c0083ea2134420a43e5a223402))
* display current provider name on error ([72d07f2](https://github.com/avante-corp/avante.nvim/commit/72d07f217aa652c18381daeec4ce145f1793a953))
* **doc:** add code to generate doc via code annotations ([259e61d](https://github.com/avante-corp/avante.nvim/commit/259e61d15cc8e835d1aa1b468846f4c20462974c))
* **docgen:** check the generated doc ([07b1696](https://github.com/avante-corp/avante.nvim/commit/07b1696493fbb940c887bd225ae542d03d180aab))
* dont include out of cwd templates ([1b19261](https://github.com/avante-corp/avante.nvim/commit/1b1926138fdda7d4ef4bb4398cafb9ac1df1b96a))
* dont override user cursorline preference ([0f59641](https://github.com/avante-corp/avante.nvim/commit/0f59641321a37fe6b48f80781dd3e33fc1ddb4e0))
* expose all search engines at once ([1e81d32](https://github.com/avante-corp/avante.nvim/commit/1e81d3273db797f3860a28f0b61780a05bffb445))
* improve error message for 404  ([8daf90a](https://github.com/avante-corp/avante.nvim/commit/8daf90a0a6725f2575f3f1acf6e8a9b1deed1185))
* introduce mega.cmdparse and applies it to a RAG ([a70bdaa](https://github.com/avante-corp/avante.nvim/commit/a70bdaa7559a27bcc8cf7b940192448168f760be))
* keep AvanteSwitchProvider in alphabetical order ([#3222](https://github.com/avante-corp/avante.nvim/issues/3222)) ([3f9737a](https://github.com/avante-corp/avante.nvim/commit/3f9737ac0b1bd553e39cf8b80ace0ae9ab49fa96))
* label ACP providers in switch selector ([a75581d](https://github.com/avante-corp/avante.nvim/commit/a75581d539258eae783e7924255064e83efcc669))
* let user to select model and "plan" mode when using ACP ([#2998](https://github.com/avante-corp/avante.nvim/issues/2998)) ([8c84af0](https://github.com/avante-corp/avante.nvim/commit/8c84af0f09e5d9058362ac58401a8e7b047d826e))
* log absence of lazy just once at startup ([54575ec](https://github.com/avante-corp/avante.nvim/commit/54575ec3074ff90ec60705bfadbfb706116cac4a))
* log failed command ([18f7be9](https://github.com/avante-corp/avante.nvim/commit/18f7be98277ad18282c7090f8a8ae94d82edf0b8))
* **log:** use standard neovim log folder ([9180f9b](https://github.com/avante-corp/avante.nvim/commit/9180f9b361bd47b2fa8409fd3220c7f3eaa94078))
* **lua-ls:** bumped from 3.13.6 to 3.18.2 ([059cb2a](https://github.com/avante-corp/avante.nvim/commit/059cb2a82b5b5b52bbd1c52bb2abc1cdf4d113a5))
* no need to pass ALLOW_RESET anymore in env ([b3466a3](https://github.com/avante-corp/avante.nvim/commit/b3466a37eedbf218489dde8f9fbef77173d7609b))
* **providers:** update GLM model from glm-4.6 to glm-4.7 ([#2897](https://github.com/avante-corp/avante.nvim/issues/2897)) ([5e37159](https://github.com/avante-corp/avante.nvim/commit/5e37159898739c80fda5e9848aa77e184336a849))
* **rag:** ability to configure embedding size from client ([968381c](https://github.com/avante-corp/avante.nvim/commit/968381c54a8833d67dc003e216ab96e3434ceb71))
* **rag:** ability to set log level ([de32da1](https://github.com/avante-corp/avante.nvim/commit/de32da1f288ca309135d355ab589c198f28cbdc2))
* **rag:** ability to set worker number on CLI ([a12d992](https://github.com/avante-corp/avante.nvim/commit/a12d992a8ee1eb7cf51b6aa97392c514619978b2))
* **rag:** accept custom runner functions ([2b4d100](https://github.com/avante-corp/avante.nvim/commit/2b4d100e48f57d19d747fc3f5e7d4b389325fe57))
* **rag:** better handle timeout errors ([dfe860c](https://github.com/avante-corp/avante.nvim/commit/dfe860cb3aeca34855a58155f9490adbae628c4a))
* **rag:** change default folder from /tmp to $XDG_STATE_HOME ([cd157ef](https://github.com/avante-corp/avante.nvim/commit/cd157ef78f677bdc0b42d1614c79985e0bbbc9fa))
* **rag:** configure service URL and derive launch port ([aa05b85](https://github.com/avante-corp/avante.nvim/commit/aa05b85fb2d139307ad3f3801c3683cb1a1318f1))
* **rag:** correctly forwards some errors ([a495a49](https://github.com/avante-corp/avante.nvim/commit/a495a49f19212c3ee399e5e784bf151e3857e367))
* **rag:** dont read log level from env ([25f47a6](https://github.com/avante-corp/avante.nvim/commit/25f47a61bcc5a85e16dcb4339c14756038c2cd6c))
* **rag:** dont read port from env anymore ([098b9cb](https://github.com/avante-corp/avante.nvim/commit/098b9cb1e207dc1efa04b5c388371d5e886cd5a9))
* **rag:** dont start the server when calling --help ([2933f4d](https://github.com/avante-corp/avante.nvim/commit/2933f4da15f85e823832dcb8ac86178b2c28119a))
* **rag:** export starters and accept Docker launch options ([12ae386](https://github.com/avante-corp/avante.nvim/commit/12ae386d11621e6323ccd759c5c63384172179e6))
* **rag:** expose run_rag_service ([2a87492](https://github.com/avante-corp/avante.nvim/commit/2a8749240eccb95b2d00a696b7b44712f2f2a6c7))
* **rag:** hardcode available provider to give better error feedback ([d13d8ea](https://github.com/avante-corp/avante.nvim/commit/d13d8eabf88a2859c9e2ef28608f31891d413368))
* **rag:** load ignore file from XDG_CONFIG_HOME when available ([49a3e85](https://github.com/avante-corp/avante.nvim/commit/49a3e854233177e1ea2ff25f368f07b59b4e6778))
* **rag:** log persisting storage directory ([7ec367c](https://github.com/avante-corp/avante.nvim/commit/7ec367cbf251a0d97fb5620a8c727f9b1d5ae256))
* **rag:** pass arguments on the CLI ([2a87492](https://github.com/avante-corp/avante.nvim/commit/2a8749240eccb95b2d00a696b7b44712f2f2a6c7))
* **rag:** pass arguments via CLI instead of environment variables ([2a87492](https://github.com/avante-corp/avante.nvim/commit/2a8749240eccb95b2d00a696b7b44712f2f2a6c7))
* **rag:** try to ignore .jj folder ([24715bd](https://github.com/avante-corp/avante.nvim/commit/24715bd7f4822a726f175ddab17e7cc6a349c511))
* relocate acp log ([#3063](https://github.com/avante-corp/avante.nvim/issues/3063)) ([99ff1cf](https://github.com/avante-corp/avante.nvim/commit/99ff1cf644a9bc9c99eb5d00453e446e529b2ce3))
* rename "nix" runner with "native" ([1840a5a](https://github.com/avante-corp/avante.nvim/commit/1840a5abc74de145e1b6c8132457f6009caf987e))
* rename AvanteToggle into Avante toggle ([d55d6ee](https://github.com/avante-corp/avante.nvim/commit/d55d6eee1927382777b71a2873218629aa39bef5))
* rename rag-service -&gt; avante-rag-service ([24f223b](https://github.com/avante-corp/avante.nvim/commit/24f223b182bff4cb1687582c24ab62cb080eda47))
* restore last selected model if no default provider is set in config ([ae96612](https://github.com/avante-corp/avante.nvim/commit/ae96612074b94001562dbc572c97b0f53364c71b))
* save choice of SwitchProvider with --save ([568669f](https://github.com/avante-corp/avante.nvim/commit/568669fbf42268d6cca96891c0b17d7ef89b11b3))
* select models for current provider only ([39c1e4e](https://github.com/avante-corp/avante.nvim/commit/39c1e4e18bbe92155daf9093ac8291d61c451d0f))
* Show acp mode header info ([162c0b6](https://github.com/avante-corp/avante.nvim/commit/162c0b6eb23b783965ffbc946710cb0e3a86a677))
* show selected item for native selector ([#2915](https://github.com/avante-corp/avante.nvim/issues/2915)) ([e1e70be](https://github.com/avante-corp/avante.nvim/commit/e1e70be8ee34144d3ce4b0608e9b30aab3feb701))
* **sidebar:** focus the input when pressing i in the result window ([7f3fbf9](https://github.com/avante-corp/avante.nvim/commit/7f3fbf9576f21d67a903b470160b506206dbb0e2))
* **slashcommands:** add /resume ([b7de9ec](https://github.com/avante-corp/avante.nvim/commit/b7de9ec0e57352a10681bb3697c91694f7d6e7f9))
* speedup loading ([#3177](https://github.com/avante-corp/avante.nvim/issues/3177)) ([2865859](https://github.com/avante-corp/avante.nvim/commit/286585987bec8f70ca8fcb8b1252704e224a908e))
* **speedup:** require pkce when needed ([71df5ad](https://github.com/avante-corp/avante.nvim/commit/71df5ad061ef62c8cc0357c3ebc8dac796313f53))
* support bedrocks inference profile ARNs ([#2910](https://github.com/avante-corp/avante.nvim/issues/2910)) ([a45acbf](https://github.com/avante-corp/avante.nvim/commit/a45acbf56a3129dcf35249783330a463c076a546))
* support configuration via global vim.g.avante ([d2184db](https://github.com/avante-corp/avante.nvim/commit/d2184db6aa45cf1e701d4412dc57efca2061ed9c))
* support llama.cpp embeddings ([24715bd](https://github.com/avante-corp/avante.nvim/commit/24715bd7f4822a726f175ddab17e7cc6a349c511))
* use vim.ui.select for AvanteSwitchProvider ([#2935](https://github.com/avante-corp/avante.nvim/issues/2935)) ([9b72d16](https://github.com/avante-corp/avante.nvim/commit/9b72d16426400fba244f525adf6cd5e4ecc26c70))
* **web_search:** add Firecrawl search engine ([fc82420](https://github.com/avante-corp/avante.nvim/commit/fc82420b9c6935c8d78e13e01d3deb59fef3188c))
* **web_search:** add Serply search engine ([86d5740](https://github.com/avante-corp/avante.nvim/commit/86d5740beb8b66381799b76ba1d3766cedc5c16c))
* **zen:** accept prompt on cli ([1f90503](https://github.com/avante-corp/avante.nvim/commit/1f9050390c4d80afdcd36ce07466f915efe67685))


### Bug Fixes

* **acp:** align initialization and capabilities with ACP v1 ([bf7507e](https://github.com/avante-corp/avante.nvim/commit/bf7507ecf3d034dfbed0916159ea5987ab38561f))
* **acp:** align session setup and lifecycle with ACP v1 ([ea24ed7](https://github.com/avante-corp/avante.nvim/commit/ea24ed772ac8d27bcbe464d13946cf598c445e03))
* **acp:** avoid stale client state ([131b40b](https://github.com/avante-corp/avante.nvim/commit/131b40b8530400766767e1204603f2661637fb91))
* **acp:** clarify client implementation errors ([944db77](https://github.com/avante-corp/avante.nvim/commit/944db7728128865556fadd72c4c12b1349c13c52))
* **acp:** clarify rejected operation state ([04064dd](https://github.com/avante-corp/avante.nvim/commit/04064dd38e94223dfef13d387731c89286632c87))
* **acp:** clarify unrecoverable client error ([35597dd](https://github.com/avante-corp/avante.nvim/commit/35597dd664c2f8c8885e529ca7c394e4a5e65ff1))
* **acp:** declare _replayed on BaseSessionUpdate for typecheck ([cc8d467](https://github.com/avante-corp/avante.nvim/commit/cc8d4677f23aa7f76d477d254a76a7cacfb7edf7))
* **acp:** don't replay previous session when opening a new chat ([664d298](https://github.com/avante-corp/avante.nvim/commit/664d29844e3643c31cd9c21958833c00ca662bbf))
* **acp:** encode file URIs with vim.uri_from_fname ([7af6d62](https://github.com/avante-corp/avante.nvim/commit/7af6d62af9d971826f7d072055011027568d7ea7))
* **acp:** fix error when using in acp repos ([#2904](https://github.com/avante-corp/avante.nvim/issues/2904)) ([a27b821](https://github.com/avante-corp/avante.nvim/commit/a27b821cc1f9fec70d7b7dc4a42c6dbd76266997))
* **acp:** Fix session reload status ([8a26d93](https://github.com/avante-corp/avante.nvim/commit/8a26d930d7bc26857d4f897c7dba8bdd562d8448))
* **acp:** follow agent locations on tool_call_update and reduce grace period ([#3141](https://github.com/avante-corp/avante.nvim/issues/3141)) ([460af39](https://github.com/avante-corp/avante.nvim/commit/460af39d32f59ad225f1f82acd9158d05dd7c8a7))
* **acp:** hardcode version info until version is managed automatically ([6c9fdf7](https://github.com/avante-corp/avante.nvim/commit/6c9fdf7c92a9ea93409208972991ce265ec574d3))
* **acp:** identify provider in config warning ([8d77787](https://github.com/avante-corp/avante.nvim/commit/8d77787ed8b806fd746bc3105a76f9ad58752fed))
* **acp:** ignore replayed session/load updates ([317b026](https://github.com/avante-corp/avante.nvim/commit/317b026e4c88f4b100cac5a8e1b8854825053bea))
* **acp:** never send an empty prompt array for the edit flow ([b4cc3c9](https://github.com/avante-corp/avante.nvim/commit/b4cc3c90ce96ec9ca54790c0e5e4afde78abda69))
* **acp:** preserve message boundaries using message IDs ([35bea9f](https://github.com/avante-corp/avante.nvim/commit/35bea9f21fff7014f6a915861bb2d493d913def8))
* **acp:** recover Codex stale sessions ([2fd012c](https://github.com/avante-corp/avante.nvim/commit/2fd012c107ce98d87195f231a6df3c1b34b92925))
* **acp:** reduce pending event queue limit ([2d19258](https://github.com/avante-corp/avante.nvim/commit/2d19258add3e425cd410fbaa648b80fd445a7707))
* **acp:** report unsupported transport type ([4baa1f8](https://github.com/avante-corp/avante.nvim/commit/4baa1f8458236264e3bdfa549a5a570a263051e6))
* **acp:** return JSON-RPC error for fs/read_text_file on missing files ([#2849](https://github.com/avante-corp/avante.nvim/issues/2849)) ([0336666](https://github.com/avante-corp/avante.nvim/commit/0336666a739a68925de8f15dd6b0381faabba0b0))
* **acp:** switch history before opening sidebar in select_history ([e4f0a7b](https://github.com/avante-corp/avante.nvim/commit/e4f0a7b5f5b389458b4d7f5a54a1f38bd80bc5b7))
* add missing `local` to platform variable in utils ([#2983](https://github.com/avante-corp/avante.nvim/issues/2983)) ([98b7fc2](https://github.com/avante-corp/avante.nvim/commit/98b7fc255aa28a352f97dd4c0c0ab2a13b0b0657))
* Add model_name to top container with optional styling ([#2984](https://github.com/avante-corp/avante.nvim/issues/2984)) ([348be57](https://github.com/avante-corp/avante.nvim/commit/348be57354a8ac232b599474069b0e518308a9a3))
* address review comments on provider API compat PR ([adec759](https://github.com/avante-corp/avante.nvim/commit/adec75957134b8ab4a37da35151671c2849f8599))
* **api:** fix error detection ([9d4adc9](https://github.com/avante-corp/avante.nvim/commit/9d4adc9790e2b2a075874b2794752af571a43de7))
* apply StyLua formatting to bedrock.lua ([#2912](https://github.com/avante-corp/avante.nvim/issues/2912)) ([e89eb79](https://github.com/avante-corp/avante.nvim/commit/e89eb79abf5754645e20aa6074da10ed20bba33c))
* avante.llm_tools.helpers.is_ignored error ([#2895](https://github.com/avante-corp/avante.nvim/issues/2895)) ([2ffe820](https://github.com/avante-corp/avante.nvim/commit/2ffe820ec11baadca7073199fbc2812b7ac0e9d8))
* AvanteBuild would not select the correct tag ([3c0341b](https://github.com/avante-corp/avante.nvim/commit/3c0341bc18ce95fe0c4ed445c444903c7db4162f))
* **AvanteBuild:** dont use local remote name ([#3178](https://github.com/avante-corp/avante.nvim/issues/3178)) ([d8dd379](https://github.com/avante-corp/avante.nvim/commit/d8dd379113a799ebc0f11292b6e7d8d7bab715ed))
* **AvanteBuild:** properly download prebuilt binaries on linux ([98c58de](https://github.com/avante-corp/avante.nvim/commit/98c58dee4ff4d78fe963cea197bb69e15595b9ca))
* avoid "Content is not an image" warning with CJK IME input ([fd1ba0a](https://github.com/avante-corp/avante.nvim/commit/fd1ba0a93f9c6c7aa45ff7f9332a07409901fe27))
* avoid avante.Sidebar appearing twice in help ([242b3d4](https://github.com/avante-corp/avante.nvim/commit/242b3d4c6e8e5c06592e3b979b617b6866eede74))
* **bedrock:** skip sigv4 curl check when using bearer token ([eba4ac8](https://github.com/avante-corp/avante.nvim/commit/eba4ac8bd9e7b1bd09a5651272e4217df765f3c1))
* **bedrock:** strip temperature for Claude 4+ models ([98d4e97](https://github.com/avante-corp/avante.nvim/commit/98d4e97082c6ffd2d18b5ebd6178671139d95ff2))
* **build:** fetch remote tags in Build.ps1 to support shallow clones ([#3213](https://github.com/avante-corp/avante.nvim/issues/3213)) ([94afb84](https://github.com/avante-corp/avante.nvim/commit/94afb841a9748f9c2cf38652879dd9f8a3e43a91))
* bumped the nvim-0.11 check ([2bd6012](https://github.com/avante-corp/avante.nvim/commit/2bd60126d067adee3307e0a95956aeb1467e7ad0))
* **ci:** make lua-typecheck stopped working ([bbe840a](https://github.com/avante-corp/avante.nvim/commit/bbe840a3966c282678842e3abacbd1ae8eff3974))
* **claude:** match "claude-sonnet-4-6" as well ([b62caf5](https://github.com/avante-corp/avante.nvim/commit/b62caf5257bb3f3c8d4ae24c90c62af1f006dc80))
* **config:** match versioned gpt codex models ([#2963](https://github.com/avante-corp/avante.nvim/issues/2963)) ([35f94a9](https://github.com/avante-corp/avante.nvim/commit/35f94a90277ebda141db780de6932bcbdb92f4f5))
* **doc:** replaced yetone/ with avante-corp where it makes sense ([88aa523](https://github.com/avante-corp/avante.nvim/commit/88aa523959f420151083876d39717cf496f84b09))
* don't set reasoning_content to empty string on assistant messages ([a4efe2b](https://github.com/avante-corp/avante.nvim/commit/a4efe2b39ebd6f5d39bacd2972066694512e8044))
* dont source jinja.vim twice ([0222885](https://github.com/avante-corp/avante.nvim/commit/0222885dff8ff17def0a78ccdeaf02c32230a55a))
* enhance CI builds, dynamic fork testing, and fix Windows paths ([#3119](https://github.com/avante-corp/avante.nvim/issues/3119)) ([09d571d](https://github.com/avante-corp/avante.nvim/commit/09d571de6b0d07c05486b7d9e948c017c5196b27))
* error message was incorrect ([7f90a33](https://github.com/avante-corp/avante.nvim/commit/7f90a3390e0342957ac0b36414e06c2acf1f60b3))
* Fix missing path argument ([d3d28cd](https://github.com/avante-corp/avante.nvim/commit/d3d28cda0208007a393a326ddcce353b82d20865))
* Fix not closed file handle in view.lua ([#3228](https://github.com/avante-corp/avante.nvim/issues/3228)) ([4d1601f](https://github.com/avante-corp/avante.nvim/commit/4d1601f6d314fb885ce042ef3d58c20198edf144))
* fix openai responses api calling ([cdd5b77](https://github.com/avante-corp/avante.nvim/commit/cdd5b77f5cc1653601356557ea132d66acd2b1a6))
* fix switches between acp and provider ([2cfb470](https://github.com/avante-corp/avante.nvim/commit/2cfb4704a7c897a9cc57705be1bb02211f74e409))
* Fix tool calling status ([00f6ffb](https://github.com/avante-corp/avante.nvim/commit/00f6ffb64c9ff24fc940c3e98060d2c27f67a317))
* **flake:** add missing lockfile ([1448c52](https://github.com/avante-corp/avante.nvim/commit/1448c525da95dcb05ffb70f4a9b7519f5a45a86d))
* **gemini:** bump the default model ([d1fa2c8](https://github.com/avante-corp/avante.nvim/commit/d1fa2c8bdb810eb8600031efec4df602459f4c97))
* **gitignore:** ignore generated tags-* ([bdf42ce](https://github.com/avante-corp/avante.nvim/commit/bdf42ce942440600f4144358f2d9861ae71003b3))
* gpt-5-chat is not a reasoning model ([f8a7cd1](https://github.com/avante-corp/avante.nvim/commit/f8a7cd1a606460ec0a2c4ec886bc102daccf912e))
* gracefully handle utf-8 errors ([#2834](https://github.com/avante-corp/avante.nvim/issues/2834)) ([d3ec7c7](https://github.com/avante-corp/avante.nvim/commit/d3ec7c7320151244f07252a73628b1417f694b06))
* Handle Unicode surrogate pairs ([#3068](https://github.com/avante-corp/avante.nvim/issues/3068)) ([e1ca93e](https://github.com/avante-corp/avante.nvim/commit/e1ca93e0c1d35223fd733dffbf810d673f9284dc))
* hangs on tool calling to read_todos ([#2835](https://github.com/avante-corp/avante.nvim/issues/2835)) ([de6febb](https://github.com/avante-corp/avante.nvim/commit/de6febb09438490a916af86d88b35a1c2a7a0b3f))
* history selector snacks.nvim live search error ([#2870](https://github.com/avante-corp/avante.nvim/issues/2870)) ([483c570](https://github.com/avante-corp/avante.nvim/commit/483c57013c9b02a049dab059f58e49a0bd192eb3))
* **history:** correct title type check in History.from_file() ([#2898](https://github.com/avante-corp/avante.nvim/issues/2898)) ([7a9fbbd](https://github.com/avante-corp/avante.nvim/commit/7a9fbbd4ddc9affc6a33bff644b1af7c0f908e74))
* **history:** don't write a new chat to disk until it's used ([8b38e85](https://github.com/avante-corp/avante.nvim/commit/8b38e8575d0310bd3f584e49c4d7edca507355f8))
* **history:** improve parameter display in get_tool_display_name function ([#2822](https://github.com/avante-corp/avante.nvim/issues/2822)) ([44b5948](https://github.com/avante-corp/avante.nvim/commit/44b594863c1abf72690ae82651fb70c0b9adeeaa))
* **history:** preserve valid timestamps when loading ([c1157be](https://github.com/avante-corp/avante.nvim/commit/c1157befe66a72acac8665a0c4ee9cdccd1cff43))
* **history:** render ACP tool output from standard content ([e2303e3](https://github.com/avante-corp/avante.nvim/commit/e2303e369dcedcbe44740012f309a6faf37859fa))
* **history:** use ACP titles directly for tool display ([4de38ae](https://github.com/avante-corp/avante.nvim/commit/4de38aeb055f0199d0e42d43bba7db1b87aebf7b))
* **kimi-acp:** kimi acp tool call update is missing the kind field ([#2814](https://github.com/avante-corp/avante.nvim/issues/2814)) ([7f48770](https://github.com/avante-corp/avante.nvim/commit/7f48770e66684e9a7d4d5b9c47505a23e0167a6e))
* **list_models:** inherit list_models as well ([b340a18](https://github.com/avante-corp/avante.nvim/commit/b340a18c1058b99324e66cbbefd6a96dcefdecd5))
* llm_api_key error in launch_rag_service ([#2866](https://github.com/avante-corp/avante.nvim/issues/2866)) ([521633a](https://github.com/avante-corp/avante.nvim/commit/521633a0f58e8fba392c7f8a070d169604678eb5))
* **llm:** address review feedback ([16dc348](https://github.com/avante-corp/avante.nvim/commit/16dc3484395f2f8f2658d2b8e6aedfc56dd9b17e))
* **llm:** keep API keys off curl's command line ([efb9798](https://github.com/avante-corp/avante.nvim/commit/efb979853cdea9bca7f75080bb6d5a6c859c57ab))
* **log:** build reverse log level lookup without mutating the iterated table ([a5cb87b](https://github.com/avante-corp/avante.nvim/commit/a5cb87bddec4e60941fe7cfd700f1451896d1c93))
* **lua_ls:** could not find plenary.Path ([2cab1e1](https://github.com/avante-corp/avante.nvim/commit/2cab1e14c9eb9501d0e10537e80c9ba8d471ba98))
* **lua-ls:** previous change broke .luarc.json ([d5832b6](https://github.com/avante-corp/avante.nvim/commit/d5832b60f2fd599565509147568699bc21eb2ede))
* make acp client send requests async ([#2848](https://github.com/avante-corp/avante.nvim/issues/2848)) ([cf352f6](https://github.com/avante-corp/avante.nvim/commit/cf352f6f4653dddbac0980c06ca3f97554f80d80))
* missing 'die' function from setup-deps.sh ([d9c326f](https://github.com/avante-corp/avante.nvim/commit/d9c326f8eec9d3dd410e1dc29bc1daf84458cc10))
* **mistral:** 'Tool call id was call_0fypS1hVX but must be a-z, A-Z, … ([#2951](https://github.com/avante-corp/avante.nvim/issues/2951)) ([2475e71](https://github.com/avante-corp/avante.nvim/commit/2475e71982cadc8d38ba20b9b6112873f33caf31))
* name for reasoning_context for openai provider ([#2940](https://github.com/avante-corp/avante.nvim/issues/2940)) ([ecc669a](https://github.com/avante-corp/avante.nvim/commit/ecc669a87deb2be95db49e53041c05a2d0980fd4))
* **openai:** improve GPT-5/GPT-6 Responses routing and preserve finalized reasoning state ([faf1ae6](https://github.com/avante-corp/avante.nvim/commit/faf1ae68271f0402f9ac6fc6897f26d112e3ac34))
* **openai:** make reasoning work for both mistral and deepseek ([6314998](https://github.com/avante-corp/avante.nvim/commit/631499812b3c719e26a3a602571c7aa38421d3e7))
* **openai:** preserve Responses API phases and skip legacy role padding ([bdffd74](https://github.com/avante-corp/avante.nvim/commit/bdffd74056f40bb6c9aea95d993b6e68a3788650))
* Optimize the UUID generator to prevent duplicate UUIDs. ([ec8392d](https://github.com/avante-corp/avante.nvim/commit/ec8392d334a492e05be3aff3e721ec0b0084b8d1))
* platform and APDDATA folder detection ([#2973](https://github.com/avante-corp/avante.nvim/issues/2973)) ([4016332](https://github.com/avante-corp/avante.nvim/commit/4016332609a82986e132edff7d9c50d1950cd5c1))
* Prevent duplicate instruction appending in generate_prompts ([#2916](https://github.com/avante-corp/avante.nvim/issues/2916)) ([a9690b9](https://github.com/avante-corp/avante.nvim/commit/a9690b91effbba913b0baec91e219e798216d2b4))
* prevent provider and model switches during generation ([ba86bb1](https://github.com/avante-corp/avante.nvim/commit/ba86bb14fc35f7705c19622771bfae7ee5f01925))
* provider API compatibility and tool schema robustness ([4465809](https://github.com/avante-corp/avante.nvim/commit/44658093e2ebd358dd1660fe790435ed0e279a5c))
* **rag:** fix the =error at startup ([2973bbd](https://github.com/avante-corp/avante.nvim/commit/2973bbd1c797e7460b2de36de2d1b5410c2304ff))
* **rag:** fixed openai_like llm call ([24715bd](https://github.com/avante-corp/avante.nvim/commit/24715bd7f4822a726f175ddab17e7cc6a349c511))
* **rag:** fixed you should define `IndexingHistory`, ([404ae2a](https://github.com/avante-corp/avante.nvim/commit/404ae2afec81a02c6f4d3ec6ede77463cc6a05b3))
* **rag:** mismatch between python and lua code when requesting indexing_status ([f8c4dca](https://github.com/avante-corp/avante.nvim/commit/f8c4dcaa5532d2d0a87fc782f2c22416a6f35079))
* **rag:** schedule project registration independently of launch ([113beb5](https://github.com/avante-corp/avante.nvim/commit/113beb562e0a6f357c014d23abdc4582871ae024))
* **rag:** updated BASE_DATA_DIR to use the same as specified in lua ([2a87492](https://github.com/avante-corp/avante.nvim/commit/2a8749240eccb95b2d00a696b7b44712f2f2a6c7))
* remove default result header title ([9f13c15](https://github.com/avante-corp/avante.nvim/commit/9f13c158447da06a703b4fb3ee5d8e782b8bf3bb))
* resolve CI typecheck and unit test failures ([#2981](https://github.com/avante-corp/avante.nvim/issues/2981)) ([6976258](https://github.com/avante-corp/avante.nvim/commit/697625800cb1f8b8443bfbd2c1d910666ac35cac))
* respect Config.debug during acp client session ([#2857](https://github.com/avante-corp/avante.nvim/issues/2857)) ([bbf6d8f](https://github.com/avante-corp/avante.nvim/commit/bbf6d8f0d9aa072a2ccffc7701936eaa71985f92))
* revert vim.text.diff to vim.diff for Neovim 0.10 compatibility ([0670b91](https://github.com/avante-corp/avante.nvim/commit/0670b91a8bc1146f0337a3b6442f4634210423c5))
* set execute bit on contrib/avante ([3053d7a](https://github.com/avante-corp/avante.nvim/commit/3053d7abc160e3d318e9737e8c10e72b3c2521b6))
* **setup-deps:** make shebang nixos-compatible ([#3026](https://github.com/avante-corp/avante.nvim/issues/3026)) ([0764277](https://github.com/avante-corp/avante.nvim/commit/0764277185fd51858db408f3a70f7111868fc87c))
* silence log error when flush doesnt exist ([3d1e0a8](https://github.com/avante-corp/avante.nvim/commit/3d1e0a89c1b6d9180b67820585bb460e54bafa7b))
* Silient codex _auth/status_update notification ([#3233](https://github.com/avante-corp/avante.nvim/issues/3233)) ([18fc40b](https://github.com/avante-corp/avante.nvim/commit/18fc40bd1d1975de63fa53e64a6c68036857102c))
* simplify ACP session not found matching ([52b5457](https://github.com/avante-corp/avante.nvim/commit/52b5457ff36f5c6d92528d30c2785ccd5a0fe4d0))
* skip Cargo.lock hook when no release PR is returned ([a9d3454](https://github.com/avante-corp/avante.nvim/commit/a9d3454c892d62fdf68cd593d0dfeac60f6fa849))
* Snacks picker format config ([#2828](https://github.com/avante-corp/avante.nvim/issues/2828)) ([ca95e03](https://github.com/avante-corp/avante.nvim/commit/ca95e0386433da2077184719886fa658257261a3))
* **suggestion:** fix nil current_lines when the buffer gets padded ([b93f9f7](https://github.com/avante-corp/avante.nvim/commit/b93f9f7f266a3686c2a1ea401be13adbd935e5e1))
* support cancelling acp providers ([#2847](https://github.com/avante-corp/avante.nvim/issues/2847)) ([80f7079](https://github.com/avante-corp/avante.nvim/commit/80f7079556c6acf3d3effa13c22f0e4fd00bcffd))
* **templates:** incorrect templates lead to uncomprehensible crash ([07a1df8](https://github.com/avante-corp/avante.nvim/commit/07a1df89781d4f23d50cff352729e8b2cc9c5193))
* **test:** now are now using vim.schedule for the response so let's wait for result to ([4eb9c1f](https://github.com/avante-corp/avante.nvim/commit/4eb9c1f35ddaec22eee40072b92be448311a1fe3))
* typo in vertex claude endpoint url ([#2871](https://github.com/avante-corp/avante.nvim/issues/2871)) ([2afb705](https://github.com/avante-corp/avante.nvim/commit/2afb70537fc774792952a23af9473e5fc8d9422c))
* Update avante's winbar after selecting new provider ([62e1d93](https://github.com/avante-corp/avante.nvim/commit/62e1d934a7f18644d6cdae764d3ef4ecd10529da))
* use dictionaries for empty objects ([#2929](https://github.com/avante-corp/avante.nvim/issues/2929)) ([d80b796](https://github.com/avante-corp/avante.nvim/commit/d80b7966c0505809e83e408353bbe8cb3394936d))
* use revision as version ([68ff1c4](https://github.com/avante-corp/avante.nvim/commit/68ff1c460237f711a84828b1978522414f6de455))
* **web_search:** call on_complete outside the fast event context ([a22876b](https://github.com/avante-corp/avante.nvim/commit/a22876b1181b7de02cc108f177158aad41a6f3ca))
* **win:** correct project directory path resolution on Windows ([#3099](https://github.com/avante-corp/avante.nvim/issues/3099)) ([66bc692](https://github.com/avante-corp/avante.nvim/commit/66bc692eb6e93334f8a5600b93cd39b6cff311c3))
* wrap nvim_del_autocmd in vim.schedule to avoid fast event context error ([#2873](https://github.com/avante-corp/avante.nvim/issues/2873)) ([b62b637](https://github.com/avante-corp/avante.nvim/commit/b62b6370fcf32c3b10dfb24d1150b4c16f52902f))


### Miscellaneous Chores

* we never used REPO_OWNER/REPO_NAME ([5f0d09e](https://github.com/avante-corp/avante.nvim/commit/5f0d09e5016bf19418e71f81baa7e0ed6e50b61b))


### Code Refactoring

* move some of the sidebar setup code to ftplugin/ ([ea06bb7](https://github.com/avante-corp/avante.nvim/commit/ea06bb7fd5222d9e22eb4cf2337d22c845fe7451))
* replace plenary.curl with vim.net for web_search ([1831636](https://github.com/avante-corp/avante.nvim/commit/18316361891e59f3d18732fea0b1fe68c8be56e9))


### Continuous Integration

* build before creating release ([3c63a9e](https://github.com/avante-corp/avante.nvim/commit/3c63a9e99cea19103dd72c15f6d6655ecfafaadc))
* dont chaincall luarocks-upload ([5e16297](https://github.com/avante-corp/avante.nvim/commit/5e16297284170419e3c605963539a76606213c98))
* fix target-branch  ([1219b2d](https://github.com/avante-corp/avante.nvim/commit/1219b2df3e4942860c86ad5ea5afc4825e0b4d4f))

## [0.4.3](https://github.com/avante-corp/avante.nvim/compare/v0.4.2...v0.4.3) (2026-10-20)


### Continuous Integration

* dont chaincall luarocks-upload ([bcbe3b1](https://github.com/avante-corp/avante.nvim/commit/bcbe3b145620e7cf21219ca2d02bb6f2a99de600))

## [0.4.2](https://github.com/avante-corp/avante.nvim/compare/v0.4.0...v0.4.2) (2026-10-19)


### ⚠ BREAKING CHANGES

* dont include out of cwd templates

### Features

* **acp:** add :Avante acp sessions to list and resume agent sessions ([99ee143](https://github.com/avante-corp/avante.nvim/commit/99ee14397d2106e7ec6494dc579797127d3367e3))
* Add support for gpt 6 model family ([8e54c3f](https://github.com/avante-corp/avante.nvim/commit/8e54c3f15f262c5c423c21f83d8675781d909254))
* **AvanteSwitchProvider:** accepter filters ([1edd5e5](https://github.com/avante-corp/avante.nvim/commit/1edd5e5bfc0b3c1bfe7f1001888729df2ac359cc))
* dont include out of cwd templates ([1b19261](https://github.com/avante-corp/avante.nvim/commit/1b1926138fdda7d4ef4bb4398cafb9ac1df1b96a))
* label ACP providers in switch selector ([a75581d](https://github.com/avante-corp/avante.nvim/commit/a75581d539258eae783e7924255064e83efcc669))
* Show acp mode header info ([162c0b6](https://github.com/avante-corp/avante.nvim/commit/162c0b6eb23b783965ffbc946710cb0e3a86a677))
* **sidebar:** focus the input when pressing i in the result window ([7f3fbf9](https://github.com/avante-corp/avante.nvim/commit/7f3fbf9576f21d67a903b470160b506206dbb0e2))
* **web_search:** add Firecrawl search engine ([fc82420](https://github.com/avante-corp/avante.nvim/commit/fc82420b9c6935c8d78e13e01d3deb59fef3188c))
* **web_search:** add Serply search engine ([86d5740](https://github.com/avante-corp/avante.nvim/commit/86d5740beb8b66381799b76ba1d3766cedc5c16c))
* **zen:** accept prompt on cli ([1f90503](https://github.com/avante-corp/avante.nvim/commit/1f9050390c4d80afdcd36ce07466f915efe67685))


### Bug Fixes

* **acp:** align initialization and capabilities with ACP v1 ([bf7507e](https://github.com/avante-corp/avante.nvim/commit/bf7507ecf3d034dfbed0916159ea5987ab38561f))
* **acp:** align session setup and lifecycle with ACP v1 ([ea24ed7](https://github.com/avante-corp/avante.nvim/commit/ea24ed772ac8d27bcbe464d13946cf598c445e03))
* **acp:** declare _replayed on BaseSessionUpdate for typecheck ([cc8d467](https://github.com/avante-corp/avante.nvim/commit/cc8d4677f23aa7f76d477d254a76a7cacfb7edf7))
* **acp:** don't replay previous session when opening a new chat ([664d298](https://github.com/avante-corp/avante.nvim/commit/664d29844e3643c31cd9c21958833c00ca662bbf))
* **acp:** hardcode version info until version is managed automatically ([6c9fdf7](https://github.com/avante-corp/avante.nvim/commit/6c9fdf7c92a9ea93409208972991ce265ec574d3))
* **acp:** ignore replayed session/load updates ([317b026](https://github.com/avante-corp/avante.nvim/commit/317b026e4c88f4b100cac5a8e1b8854825053bea))
* **acp:** never send an empty prompt array for the edit flow ([b4cc3c9](https://github.com/avante-corp/avante.nvim/commit/b4cc3c90ce96ec9ca54790c0e5e4afde78abda69))
* **acp:** recover Codex stale sessions ([2fd012c](https://github.com/avante-corp/avante.nvim/commit/2fd012c107ce98d87195f231a6df3c1b34b92925))
* **acp:** switch history before opening sidebar in select_history ([e4f0a7b](https://github.com/avante-corp/avante.nvim/commit/e4f0a7b5f5b389458b4d7f5a54a1f38bd80bc5b7))
* fix switches between acp and provider ([2cfb470](https://github.com/avante-corp/avante.nvim/commit/2cfb4704a7c897a9cc57705be1bb02211f74e409))
* **history:** don't write a new chat to disk until it's used ([8b38e85](https://github.com/avante-corp/avante.nvim/commit/8b38e8575d0310bd3f584e49c4d7edca507355f8))
* **history:** preserve valid timestamps when loading ([c1157be](https://github.com/avante-corp/avante.nvim/commit/c1157befe66a72acac8665a0c4ee9cdccd1cff43))
* **llm:** address review feedback ([16dc348](https://github.com/avante-corp/avante.nvim/commit/16dc3484395f2f8f2658d2b8e6aedfc56dd9b17e))
* **llm:** keep API keys off curl's command line ([efb9798](https://github.com/avante-corp/avante.nvim/commit/efb979853cdea9bca7f75080bb6d5a6c859c57ab))
* **log:** build reverse log level lookup without mutating the iterated table ([a5cb87b](https://github.com/avante-corp/avante.nvim/commit/a5cb87bddec4e60941fe7cfd700f1451896d1c93))
* **lua_ls:** could not find plenary.Path ([2cab1e1](https://github.com/avante-corp/avante.nvim/commit/2cab1e14c9eb9501d0e10537e80c9ba8d471ba98))
* **openai:** improve GPT-5/GPT-6 Responses routing and preserve finalized reasoning state ([faf1ae6](https://github.com/avante-corp/avante.nvim/commit/faf1ae68271f0402f9ac6fc6897f26d112e3ac34))
* **openai:** preserve Responses API phases and skip legacy role padding ([bdffd74](https://github.com/avante-corp/avante.nvim/commit/bdffd74056f40bb6c9aea95d993b6e68a3788650))
* prevent provider and model switches during generation ([ba86bb1](https://github.com/avante-corp/avante.nvim/commit/ba86bb14fc35f7705c19622771bfae7ee5f01925))
* remove default result header title ([9f13c15](https://github.com/avante-corp/avante.nvim/commit/9f13c158447da06a703b4fb3ee5d8e782b8bf3bb))
* set execute bit on contrib/avante ([3053d7a](https://github.com/avante-corp/avante.nvim/commit/3053d7abc160e3d318e9737e8c10e72b3c2521b6))
* simplify ACP session not found matching ([52b5457](https://github.com/avante-corp/avante.nvim/commit/52b5457ff36f5c6d92528d30c2785ccd5a0fe4d0))
* **test:** now are now using vim.schedule for the response so let's wait for result to ([4eb9c1f](https://github.com/avante-corp/avante.nvim/commit/4eb9c1f35ddaec22eee40072b92be448311a1fe3))
* use revision as version ([68ff1c4](https://github.com/avante-corp/avante.nvim/commit/68ff1c460237f711a84828b1978522414f6de455))
* **web_search:** call on_complete outside the fast event context ([a22876b](https://github.com/avante-corp/avante.nvim/commit/a22876b1181b7de02cc108f177158aad41a6f3ca))


### Continuous Integration

* build before creating release ([3123c27](https://github.com/avante-corp/avante.nvim/commit/3123c27075ff2377526fe3a9d4076da83847486e))
* fix target-branch  ([4682f81](https://github.com/avante-corp/avante.nvim/commit/4682f810716dc297ca0fea1038692a8db65d68c1))
