package delivery

import (
	"context"
	"errors"
	"net/http"
	"os"
	"os/signal"
	"syscall"

	log "github.com/sirupsen/logrus"
	"github.com/tentens-tech/shared-lock/internal/bootstrap"
	"github.com/tentens-tech/shared-lock/internal/config"
	httpserver "github.com/tentens-tech/shared-lock/internal/delivery/http"
	"golang.org/x/sync/errgroup"

	"github.com/spf13/cobra"
)

func NewServe() *cobra.Command {
	return &cobra.Command{
		Use:   "serve",
		Short: "Start HTTP server",
		RunE:  sharedLockProcess,
	}
}

func sharedLockProcess(cmd *cobra.Command, _ []string) error {
	ctx := cmd.Context()

	errGroup, errGroupCtx := errgroup.WithContext(ctx)

	// SIGTERM is what Kubernetes and docker stop send, SIGINT is Ctrl+C.
	var runChan = make(chan os.Signal, 1)
	signal.Notify(runChan, os.Interrupt, syscall.SIGTERM)
	defer signal.Stop(runChan)

	configuration := config.NewConfig()
	if configuration.Debug {
		log.SetLevel(log.DebugLevel)
	}

	app, err := bootstrap.NewApplication(errGroupCtx, configuration)
	if err != nil {
		log.Errorf("Failed to create application instance: %v", err)
		return err
	}

	// The server is created before anything can call Shutdown on it: a signal
	// received during startup stays queued in runChan and shuts it down below.
	server := httpserver.New(app)
	server.Init(&configuration.Server)

	errGroup.Go(func() error {
		log.Printf("Server is starting on %s\n", configuration.Server.Port)
		serverErrChan := make(chan error, 1)
		go func() {
			if err := server.Start(); err != nil && !errors.Is(err, http.ErrServerClosed) {
				log.Errorf("Server encountered an error: %v", err)
				serverErrChan <- err
				return
			}
			serverErrChan <- nil
		}()

		select {
		case err := <-serverErrChan:
			if err != nil {
				return err
			}
		case interrupt := <-runChan:
			ctxWithTimeout, cancel := context.WithTimeout(
				errGroupCtx,
				configuration.Server.Timeout.Shutdown,
			)
			defer cancel()

			log.Printf("Server is shutting down due to %+v\n", interrupt)
			if err := server.Shutdown(ctxWithTimeout); err != nil {
				log.Errorf("Server was unable to gracefully shutdown due to err: %+v", err)
				return err
			}
		}

		return nil
	})

	return errGroup.Wait()
}
