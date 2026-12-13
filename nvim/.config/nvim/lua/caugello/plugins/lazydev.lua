-- lazydev: Neovim API types for lua_ls while editing this config
-- (replaces the deprecated neodev.nvim)
return {
	"folke/lazydev.nvim",
	ft = "lua",
	opts = {
		library = {
			{ path = "${3rd}/luv/library", words = { "vim%.uv" } },
		},
	},
}
