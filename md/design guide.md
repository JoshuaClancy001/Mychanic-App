# Mychanic Design Guide
*Professional Automotive Diagnostic Assistant for iPad*

## Design Philosophy

Mychanic is designed for professional automotive technicians working in busy shop environments. The design prioritizes **clarity, efficiency, and professionalism** while maintaining a modern, approachable aesthetic that builds trust and confidence.

### Core Design Principles
1. **Clarity First** - Information hierarchy that reduces cognitive load
2. **Touch-Optimized** - Large touch targets for gloved hands and iPad use
3. **Professional Trust** - Clean, technical aesthetic that conveys expertise
4. **Workflow-Driven** - UI follows natural diagnostic process flow
5. **Accessibility** - Works in various lighting conditions and for all users

---

## Color Palette

### Primary Colors
- **Mychanic Blue**: `#1A365D` (Dark blue - primary brand color)
- **Tech Blue**: `#2563EB` (Bright blue - interactive elements)
- **Success Green**: `#059669` (Passed steps, success states)
- **Warning Orange**: `#D97706` (Caution, warnings)
- **Error Red**: `#DC2626` (Failed steps, errors)

### Neutral Colors
- **Charcoal**: `#374151` (Primary text)
- **Medium Gray**: `#6B7280` (Secondary text)
- **Light Gray**: `#E5E7EB` (Borders, dividers)
- **Background Gray**: `#F9FAFB` (App background)
- **Pure White**: `#FFFFFF` (Card backgrounds, inputs)

### Semantic Colors
- **DTC Code**: `#7C3AED` (Purple - for diagnostic codes)
- **Vehicle Info**: `#0891B2` (Cyan - for vehicle details)
- **AI Chat**: White text

---

## Typography

### Font Family
**Primary**: SF Pro Display (iOS system font)
- Clean, highly legible on iPad screens
- Excellent at various sizes
- Professional appearance

### Type Scale
- **H1 - Page Headers**: 32px, Bold, Mychanic Blue
- **H2 - Section Headers**: 24px, Semibold, Charcoal
- **H3 - Subsections**: 20px, Semibold, Charcoal
- **Body Large**: 18px, Regular, Charcoal (main content)
- **Body**: 16px, Regular, Charcoal (standard text)
- **Caption**: 14px, Regular, Medium Gray (metadata)
- **Small**: 12px, Regular, Medium Gray (fine print)

### Technical Text
- **DTC Codes**: 18px, Monospace, Bold, DTC Code purple
- **VIN Numbers**: 16px, Monospace, Regular, Vehicle Info cyan
- **Step Numbers**: 24px, Bold, Tech Blue

---

## Layout & Spacing

### Grid System
- **Base Unit**: 8px (all spacing multiples of 8)
- **Content Width**: Maximum 1024px (centered on larger screens)
- **Side Margins**: 24px minimum
- **Component Spacing**: 16px between related items, 32px between sections

### Card Design
```
┌─────────────────────────────┐
│     Card Title              │ ← 16px padding
│                             │
│     Content area with       │ ← 24px padding
│     breathing room          │
│                             │
│     [Action Buttons]        │ ← 16px padding
└─────────────────────────────┘
```

### Touch Targets
- **Minimum Size**: 44x44px (Apple HIG compliance)
- **Preferred Size**: 60x60px for primary actions
- **Button Height**: 56px for main action buttons
- **Form Input Height**: 48px

---

## Component Design

### Navigation
- **Tab Bar**: Bottom navigation with 4-5 main sections
- **Header**: Clean top bar with title and essential actions
- **Back Navigation**: Consistent left-aligned back button

### Forms & Inputs
- **Text Fields**: Rounded corners (8px), subtle border, focus state with Tech Blue
- **Buttons**: 
  - Primary: Tech Blue background, white text, 8px radius
  - Secondary: White background, Tech Blue border and text
  - Destructive: Error Red background, white text
- **Chips**: Rounded pill shape for DTC codes and tags

### Status Indicators
- **Passed Steps**: Green checkmark with light green background
- **Failed Steps**: Red X with light red background  
- **Pending Steps**: Gray circle with light gray background
- **Skipped Steps**: Orange dash with light orange background

### Progress Indicators
- **Stepper**: Horizontal progress bar with step indicators
- **Loading**: Subtle spinning indicator in Tech Blue
- **Success/Error Toast**: Slide down from top with appropriate colors

---

## Screen-Specific Design

### Home/Dashboard
- **Hero Section**: Welcome message with current session or "Start New Diagnostic"
- **Quick Actions**: Large cards for common workflows
- **Recent Sessions**: List view with vehicle info and status
- **Floating Action Button**: "New Diagnostic" in bottom right

### Vehicle & Diagnostic Input Screen
*Single unified form collecting all diagnostic inputs*

**Layout Flow:**
```
┌─────────────────────────────────────┐
│  📷 VIN Scanner Section             │
│  ┌─────────────────────────────────┐ │
│  │ [Camera Viewfinder with Overlay]│ │
│  └─────────────────────────────────┘ │
│  📝 Manual VIN Entry                │
│  [___________________]  ✓           │
│                                     │
│  🚗 Vehicle Information             │
│  ┌─────────────────────────────────┐ │
│  │ 2018 Honda Civic 1.5L Turbo    │ │
│  └─────────────────────────────────┘ │
│                                     │
│  🔧 DTC Codes (comma-separated)     │
│  [P0301, P0420, P0171____]          │
│  💊 P0301  💊 P0420  💊 P0171      │
│                                     │
│  📝 Symptoms & Description          │
│  ┌─────────────────────────────────┐ │
│  │ Engine misfiring on cold start, │ │
│  │ rough idle, check engine light  │ │
│  │ came on yesterday...            │ │
│  └─────────────────────────────────┘ │
│  🎤 Voice Input  │  250/500 chars   │
│                                     │
│  [ Generate Diagnosis ] ──────────  │
└─────────────────────────────────────┘
```

**Features:**
- **Camera Section**: Full-width VIN scanner with overlay guides and manual entry fallback
- **VIN Input**: Large text field with auto-formatting and real-time validation
- **Vehicle Info Card**: Auto-populated vehicle details from VIN decode
- **DTC Input**: Text field with comma-separated code entry and real-time validation
- **DTC Chips**: Visual representation of entered codes with brief descriptions
- **Symptoms Section**: Large text area with character counter and voice input option
- **Submit Button**: Large "Generate Diagnosis" button to send all data to AI
- **Form Validation**: Real-time feedback for all inputs with clear error states

### Diagnostic Stepper
- **Progress Bar**: Clear indication of current step and overall progress
- **Step Card**: Large, readable content with clear CTAs
- **Action Buttons**: Large pass/fail/skip buttons with distinctive colors
- **Notes Section**: Expandable area for technician notes
- **Voice Controls**: Visible mic button with speech-to-text feedback

### Session Summary
- **Overview Card**: Session metadata and vehicle info
- **Step Results**: Collapsed list showing all steps and outcomes
- **Final Diagnosis**: Prominent text area for technician summary
- **Actions**: Save, Export, Start New Session

---

## Iconography

### Style Guidelines
- **Line Style**: 2px stroke weight, rounded line caps
- **Filled Icons**: For active/selected states
- **Size**: 24px standard, 32px for primary actions
- **Color**: Medium Gray default, Tech Blue for active states

### Key Icons
- **Home**: House outline
- **Search**: Magnifying glass
- **Camera**: Camera outline
- **Microphone**: Mic with sound waves
- **Checkmark**: Circle with checkmark (success)
- **X Mark**: Circle with X (failure)
- **Warning**: Triangle with exclamation
- **Info**: Circle with 'i'
- **Settings**: Gear outline
- **History**: Clock outline

---

## Animations & Interactions

### Transitions
- **Screen Changes**: Subtle slide transitions (300ms ease-out)
- **Modal Appearance**: Scale up from 0.95 to 1.0 with fade
- **Button Press**: Subtle scale down (0.95) with haptic feedback
- **Loading States**: Smooth skeleton loading or pulse animation

### Feedback
- **Haptic**: Light feedback for button taps, medium for important actions
- **Visual**: Subtle highlight on touch, clear focus states
- **Audio**: Optional confirmation sounds for voice commands

---

## Accessibility

### Visual
- **Contrast Ratios**: Minimum 4.5:1 for normal text, 3:1 for large text
- **Color Independence**: Never rely solely on color to convey information
- **Font Scaling**: Support for iOS Dynamic Type

### Interactive
- **Voice Control**: Full voice navigation support
- **Switch Control**: Compatible with external switches
- **Gesture Alternatives**: Every gesture has an alternative input method

### Cognitive
- **Clear Labels**: Descriptive button and field labels
- **Error Messages**: Specific, actionable error descriptions
- **Consistent Navigation**: Predictable interaction patterns

---

## Dark Mode Considerations

### Adapted Colors
- **Background**: `#000000` to `#1C1C1E`
- **Card Background**: `#2C2C2E`
- **Text**: White to `#FFFFFF`, secondary to `#AEAEB2`
- **Borders**: `#38383A`

### Design Principles
- Maintain contrast ratios
- Reduce bright colors slightly
- Use elevated surfaces for hierarchy
- Test in actual shop lighting conditions

---

## Brand Applications

### Logo Usage
- Primary logo on white/light backgrounds
- White logo on dark backgrounds
- Minimum size: 120px width
- Clear space: 1x logo height on all sides

### Voice & Tone
- **Professional**: Technical accuracy and expertise
- **Confident**: Clear, decisive language
- **Helpful**: Supportive, not condescending
- **Efficient**: Concise, action-oriented copy

---

## Implementation Notes

### Flutter-Specific
- Use Material Design 3 components as base
- Custom theme data for Mychanic colors
- Consistent padding using EdgeInsets.all(16) patterns
- Hero animations for shared elements between screens

### Performance
- Optimize images for iPad retina displays
- Use vector icons (SVG) for crisp rendering
- Implement proper image caching for vehicle photos
- Consider offline-first design patterns

### Testing
- Test on various iPad sizes (Mini, Air, Pro)
- Validate in different lighting conditions
- Test with actual automotive technicians
- Verify accessibility with VoiceOver enabled

---

## Future Enhancements

### Advanced Features
- **AR Integration**: Overlay diagnostic information on real engine components
- **Gesture Controls**: Swipe gestures for hands-free operation
- **Customization**: User-configurable themes and layouts
- **Integration**: Connect with shop management systems

### Responsive Design
- **iPhone Support**: Adapted layouts for smaller screens
- **Web Version**: Responsive design for shop computer access
- **Apple Watch**: Quick status updates and voice controls

---

*This design guide is a living document that should evolve based on user feedback and technological advances. The goal is to create the most efficient, professional, and trustworthy diagnostic tool for automotive technicians.*
