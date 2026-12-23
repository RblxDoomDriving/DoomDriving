-- selene: allow(undefined_variable)
return function()
	describe("Contracts", function()
		it("exige rate limiting por jugador en los cuatro eventos cliente a servidor", function()
			local contracts = require(script.Parent.Parent.Source.Contracts)
			for _, name in { "PhoneRaised", "PhoneLowered", "VideoWatched", "VideoLiked" } do
				local checks = contracts.Events[name].ServerChecks
				expect(table.find(checks, "rate limiting por jugador") ~= nil).to.equal(true)
			end
		end)

		it("acota el casi-choque a Kind habilitado y carril geometrico con desempate", function()
			local contracts = require(script.Parent.Parent.Source.Contracts)
			local checks = contracts.Events.NearMiss.ServerChecks
			expect(table.find(checks, "Config.NEAR_MISS_KINDS[Kind]=true") ~= nil).to.equal(true)
			expect(table.find(checks, "carril mas cercano en X; empate menor indice") ~= nil).to.equal(true)
		end)

		it("publica ocho eventos y contratos de ciclo de vida sin sistemas activos", function()
			local module = script.Parent.Parent.Source:FindFirstChild("Contracts")
			expect(module ~= nil).to.equal(true)
			local contracts = require(module)
			local count = 0
			local names = {
				"RunStarted",
				"RunEnded",
				"Collision",
				"NearMiss",
				"PhoneRaised",
				"PhoneLowered",
				"VideoWatched",
				"VideoLiked",
			}
			for _, name in names do
				local event = contracts.Events[name]
				expect(event ~= nil).to.equal(true)
				expect(#event.Fields > 0).to.equal(true)
				expect(#event.ServerChecks > 0).to.equal(true)
				expect(event.ServerValidated).to.equal(true)
				local phoneEvent = name == "PhoneRaised"
					or name == "PhoneLowered"
					or name == "VideoWatched"
					or name == "VideoLiked"
				expect(event.Emitter).to.equal(if phoneEvent then "client" else "server")
				expect(event.Receiver).to.equal(if phoneEvent then "server" else "client")
			end
			for _ in contracts.Events do
				count += 1
			end
			expect(count).to.equal(8)
			expect(contracts.Segment.Created).to.equal("SegmentCreated")
			expect(contracts.Segment.Recycled).to.equal("SegmentRecycled")
			expect(contracts.Segment.Emitter).to.equal("Road")
			expect(contracts.Obstacle.Tag).to.equal("Obstacle")
			expect(contracts.Obstacle.Attributes.Kind).to.equal("Car|Truck|Pedestrian|Dog|Cow|Ball")
			expect(contracts.Obstacle.Attributes.Lane).to.equal("integer:1..Config.LANE_COUNT")
			expect(table.isfrozen(contracts)).to.equal(true)
			expect(table.isfrozen(contracts.Events.RunStarted.Fields)).to.equal(true)
		end)
	end)
end
