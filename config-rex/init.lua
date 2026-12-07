require("nvim-rex-navigator")

rex.bind("ctrl+space>r", "client.config.reload")
rex.bind("ctrl+space>ctrl+space", "pane.send_key", { key = "ctrl+space" })

rex.bind("ctrl+space>ctrl+s", "pane.split", { direction = "down" })
rex.bind("ctrl+space>ctrl+v", "pane.split", { direction = "right" })

rex.bind("ctrl+space>ctrl+p", "client.tab.previous")
rex.bind("ctrl+space>ctrl+n", "client.tab.next")

rex.bind("ctrl+space>ctrl+c", "client.tab.new")

rex.bind("ctrl+space>z", "pane.zoom")

