.PHONY: dev-backend dev-frontend dev-pb dev test-api

dev-backend:
	cd packages/hopmate_server && dart_frog dev

dev-frontend:
	cd packages/hopmate_app && flutter run -d chrome

dev-pb:
	cd pocketbase && ./pocketbase serve

dev:
	make dev-pb & make dev-backend & make dev-frontend & wait

test-api:
	fish scripts/test_api.fish
