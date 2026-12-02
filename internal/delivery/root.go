package delivery

import (
	"context"

	"github.com/spf13/cobra"
)

// Version is set at build time with
// -ldflags "-X github.com/tentens-tech/shared-lock/internal/delivery.Version=...".
var Version = "dev"

var rootCmd = &cobra.Command{
	Use:     "shared-lock",
	Short:   "shared-lock server",
	Version: Version,
}

func Execute(ctx context.Context) error {
	rootCmd.Version = Version
	initCommands(rootCmd)

	if err := rootCmd.ExecuteContext(ctx); err != nil {
		return err
	}

	return nil
}

func initCommands(rootCmd *cobra.Command) {
	rootCmd.AddCommand(
		NewServe(),
	)
}
