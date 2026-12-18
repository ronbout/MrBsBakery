# Game Design Brief — Bakery Café

_Working title | Version 0.1_

## 1. Project Overview

Develop a charming, colorful Roblox bakery café game centered around preparing food, serving customers, earning money, and reinvesting earnings to improve the bakery.

The primary gameplay experience should be cooking and baking. Restaurant management and upgrades provide motivation, variety, and long-term progression rather than being the primary activity.

The game should be approachable, satisfying, visually appealing, and suitable for a broad Roblox audience.

## 2. Design Pillars

**Cooking is gameplay.**
Preparing food should be an enjoyable interactive activity, not simply pressing a button and waiting for a timer.

**Progress feels rewarding.**
Players should regularly experience meaningful accomplishments, with both functional and visual improvements to their bakery.

**The environment has personality.**
The bakery should be somewhere players enjoy spending time, independent of the gameplay mechanics.

**Easy to learn, room to master.**
Initial gameplay should be intuitive and forgiving, with increasing opportunities for efficiency, multitasking, and skill development.

**Start small, build for expansion.**
Deliver a complete, polished gameplay loop before significantly expanding the game's scope.

## 3. Core Gameplay Loop

1. An NPC customer arrives at the bakery.
2. The customer places an order.
3. The player selects and prepares the appropriate ingredients.
4. The player bakes or otherwise finishes the food.
5. The player delivers the completed order.
6. The customer pays, potentially including a tip.
7. The player reinvests earnings into equipment, recipes, capacity, and decorations.
8. Improvements introduce new gameplay opportunities.

The player should remain actively involved throughout this loop.

## 4. Initial Playable Version

### Bakery Environment

Create a small, fully functional bakery café containing:

- Customer entrance
- Ordering and serving counter
- Ingredient storage
- Food preparation station
- Oven
- Food display area
- Small customer seating area
- Upgrade purchasing mechanism

The layout should support intuitive movement between stations while leaving room for future expansion.

### Initial Menu

Begin with three recognizable baked goods:

- Chocolate chip cookies
- Strawberry cupcakes
- Frosted donuts

These are provisional menu selections. Alternative recipes are acceptable if they provide better gameplay variety.

Recipes should share some common mechanics while providing meaningful differences in preparation or finishing.

### Food Preparation

Food preparation should involve a small number of satisfying, interactive steps.

Potential interactions include:

- Selecting ingredients
- Mixing batter or dough
- Transferring food to baking equipment
- Monitoring baking progress
- Applying frosting or toppings
- Plating completed food

Avoid making every recipe unnecessarily complicated. Individual interactions should feel responsive and provide clear visual or audio feedback.

### Customers

NPC customers should:

- Enter the bakery naturally.
- Place clearly identifiable orders.
- Wait for their orders to be completed.
- React to successful service.
- Pay the player.
- Depart naturally.

Customers should have some visual variety and expressive behavior.

The early game should provide generous customer patience. Time pressure may increase as the bakery expands, but excessive punishment should be avoided.

### Earnings and Progression

Successful orders reward the player with in-game currency.

Players should be able to purchase meaningful upgrades relatively early in the experience.

Initial upgrade possibilities include:

- Faster baking equipment
- Increased baking capacity
- Additional preparation stations
- Additional customer seating
- New recipes
- Decorative improvements

Whenever practical, upgrades should visibly change the bakery or introduce new gameplay opportunities rather than merely modifying numerical statistics.

## 5. Art Direction

### Overall Style

- Cozy
- Cheerful
- Playful
- Whimsical
- Colorful
- Stylized and approachable

Favor a charming, toy-like Roblox aesthetic over photorealism or industrial restaurant design.

### Suggested Color Palette

- Strawberry pink
- Mint green
- Vanilla cream
- Soft lavender
- Warm pastel yellow

Pink should be the dominant initial accent color, complemented by other pastels to create visual variety and broad appeal.

### Environment

Potential visual elements include:

- Rounded furniture and counters
- Colorful bakery displays
- Striped awnings
- Decorative plants
- Cheerful signage
- Pastel kitchen appliances
- Warm, inviting lighting
- Oversized, recognizable baked goods

The environment should have a consistent visual identity without becoming excessively cluttered.

### Characters

Use recognizable Roblox character proportions with friendly, varied appearances.

Customer reactions, animations, and behavior should contribute to the playful atmosphere.

### User Interface

The UI should complement the bakery's visual identity through:

- Rounded panels and buttons
- Readable typography
- Recognizable food icons
- Clear order indicators
- Unobtrusive currency display
- Satisfying visual feedback
- Support for desktop and mobile interaction

Avoid dense management dashboards and unnecessary screen clutter.

### Audio and Feedback

Where practical, include:

- Pleasant background music
- Mixing and preparation sounds
- Oven completion sounds
- Cheerful customer reactions
- Satisfying payment and upgrade effects

Use only original, appropriately licensed, or authorized assets.

## 6. Initial Scope Constraints

The first playable version should prioritize:

- A single-player bakery experience
- One attractive bakery environment
- Three recipes
- Functional NPC customers
- Interactive food preparation
- A complete ordering and serving system
- Currency rewards
- At least three meaningful upgrades
- Basic onboarding through intuitive interactions or contextual guidance

The following are outside the initial scope unless their inclusion requires minimal additional effort:

- Multiplayer cooperation
- Employee hiring and automation
- Custom restaurant construction
- Multiple restaurant locations
- Large recipe catalogs
- Complex ingredient supply chains
- Monetization
- Daily quests
- Seasonal events

These may become future expansion opportunities.

## 7. Technical Expectations

Use appropriate Roblox development practices, including:

- Modular Luau architecture
- Strict typing where practical
- Clear separation of responsibilities
- Configurable recipes, equipment, rewards, and upgrades
- Server-authoritative currency and progression
- Event-driven systems where appropriate
- Consistent naming conventions
- Maintainable, readable code

Avoid unnecessary architectural complexity. Design for reasonable expansion without building infrastructure for speculative future features.

Prefer native Roblox functionality and procedurally constructed assets where practical. Identify any external asset requirements or limitations before introducing dependencies.

## 8. Development Philosophy

This project is also an experiment in AI-driven game development.

The AI developer is expected to exercise independent judgment regarding:

- Technical architecture
- Gameplay implementation
- Environment construction
- Interaction design
- User interface design
- Visual presentation
- Testing and debugging
- Initial gameplay balancing

Work in manageable, independently testable milestones.

Prioritize a working, enjoyable experience over theoretical architectural perfection.

Identify significant design decisions, technical limitations, and deviations from this brief. Minor implementation decisions may be made independently.

## 9. Initial Success Criteria

The first playable release should allow a new player to:

1. Enter an attractive bakery.
2. Understand how to begin without extensive written instructions.
3. Receive a customer order.
4. Interactively prepare and complete a recipe.
5. Successfully serve the customer.
6. Earn currency.
7. Purchase a meaningful upgrade.
8. Experience the benefit of that upgrade in subsequent gameplay.

Target approximately 10–15 minutes of satisfying initial gameplay, with the first meaningful upgrade achievable within the first few minutes.

The result should feel like a small but complete Roblox game, rather than a collection of disconnected technical demonstrations.

## 10. Guiding Principle

**Make baking fun. Make progress satisfying. Make the bakery somewhere players want to return to.**
