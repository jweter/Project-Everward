extends RefCounted
# Educational metadata only. Native IDs, states, and transaction gates remain authoritative.
const METHODS = {
	"scan_xrf":["XRF (X-ray fluorescence spectroscopy)","Measure versioned characteristic K-alpha channels (Ti, Mn, Fe, Ni, Cu, Zn in model v2); counts versus keV.","Qualitative screening only; not concentration, compound identity or crystalline structure."],
	"calibrate_xrf":["XRF energy-axis reference check","Compare nominal characteristic Fe and Cu lines with the synthetic reference.","Modeled reference check only; no concentration calibration or certified reference material."],
	"install_xrf":["XRF (X-ray fluorescence spectroscopy) prototype installation","Commit an earned conductor to an abstract in-game module.","Installation only; no real equipment design or analytical result."],
	"inspect":["Visual inspection / optical metrology","Observe a staged specimen with optics; geometric diameter proxy in m.","Not microscopy or spectroscopy; shape and composition are not established."],
	"crush":["Mechanical compression / fracture test","Apply a known fixture load; record force in N and fracture or survival.","Not hardness or compressive strength without geometry and stress measurement."],
	"higher_load":["Mechanical compression / fracture test","Repeat at a higher verified load; record force in N.","Survival at a given load is not a universal strength rating."],
	"fragments":["Sieve classification","Separate fragmented material into modeled fine and coarse mass fractions in kg.","No measured aperture or particle-size distribution; composition unknown."],
	"burn":["Controlled oxidation test","Weigh a hot spot in vacuum (gas leaving: physical), then in rock gas (oxygen taken up: chemical).","Shows that a reaction happens, not which compound forms."],
	"melt":["Controlled heating / phase observation","Observe melting or survival under a bounded heat/cool cycle.","Not DSC or a precise melting-point determination."],
	"electrical":["Two-terminal DC resistance test","Apply modeled 1 V bias; measure contact resistance in ohms.","Contact geometry affects resistance; not bulk conductivity."],
	"thermal":["Controlled heat-pulse test","Apply modeled heat input and observe temperature rise in K.","Not differential scanning calorimetry (DSC); intrinsic heat capacity unknown."],
	"bias_pulse":["Bipolar DC voltage-pulse test","Measure current and relaxation after reversing a +/-0.5 V bias.","Not electrochemical impedance spectroscopy (EIS); ion transport and capacity unknown."],
	"measure_density":["Gravimetric / optical density estimation","Use mass and spherical volume proxy to estimate apparent density in kg/m3.","Not pycnometry; shape and porosity can affect estimate."],
	"cast_blank":["Casting","Melt and resolidify a blank in a modeled mold.","Manufacturing process, not analytical identification."],
	"refine":["Modeled melt separation","Separate retained and rejected mass fractions.","No chemical purity assay or experimentally identified phase."],
	"qualify_electrical":["DC electrical screening","Screen a scoped precursor using a modeled 1 V test.","Not a universal material or component rating."],
	"inspect_electrical":["DC electrical quality-control test","Check the formed electrical component under the scoped test conditions.","Qualification is limited to the native fixture."],
	"qualify_drive":["Actuator force test","Measure modeled force under the scoped fixture conditions.","Not a general motor performance certification."],
	"qualify_pv":["Photovoltaic response test","Screen a precursor under the modeled photovoltaic fixture.","Not a calibrated solar-cell efficiency measurement."],
	"inspect_collector":["Photovoltaic quality-control test","Verify scoped collector response.","Not a full I-V characterization or certified efficiency."],
	"qualify_tray":["Tray precursor qualification","Check scoped material suitability for the tray recipe.","No chemical identity inferred."],
	"inspect_tray":["Tray dimensional quality control","Check scoped tray recipe completion and inspection.","Not a general dimensional certification."]
}
const FUTURE = [
	["XRF","X-ray fluorescence spectroscopy","Characteristic secondary X-ray energies; elemental analysis of suitable solids.","Reference standards and matrix effects matter; not molecular identity or crystal structure."],
	["XRD","X-ray diffraction","Diffraction pattern versus angle; crystalline phase information.","Requires suitable geometry and reference patterns; amorphous material is harder to characterize."],
	["ICP-OES","Inductively coupled plasma optical emission spectrometry","Element-specific optical emission; elemental concentration.","Suitable sample introduction and calibration required; not molecular speciation."],
	["ICP-MS","Inductively coupled plasma mass spectrometry","Mass-to-charge signals; trace elements and isotope ratios.","Interferences, sample preparation and standards matter."],
	["HPLC","High-performance liquid chromatography","Retention and detector response for separated dissolved compounds.","Requires suitable solvent, column and reference standards; retention alone does not prove identity."],
	["GC-MS","Gas chromatography-mass spectrometry","Retention and mass spectra of suitable volatile or derivatized compounds.","Thermal stability and sample preparation matter; identification needs reference evidence."],
	["FTIR","Fourier-transform infrared spectroscopy","Infrared absorption bands; molecular vibrations and functional groups.","Overlapping bands and matrix effects can limit identification."],
	["UV-Vis","Ultraviolet-visible spectroscopy","Absorbance versus wavelength; calibrated concentration estimates.","Requires appropriate blanks, optical path and calibration."],
	["DSC","Differential scanning calorimetry","Differential heat flow versus temperature or time.","Requires calibrated thermal program; not a simple heat pulse."],
	["TGA","Thermogravimetric analysis","Mass versus temperature or time under controlled conditions.","Atmosphere and heating program affect interpretation."],
	["SEM-EDS","Scanning electron microscopy with energy-dispersive X-ray spectroscopy","Microstructure and localized elemental signals.","Sample preparation and interaction volume limit interpretation."],
	["EIS","Electrochemical impedance spectroscopy","Complex impedance versus frequency.","Requires controlled perturbation and validated interpretation; not a DC pulse."]
]
static func method(id: String) -> Array:
	if METHODS.has(id):
		return METHODS[id].duplicate()
	if id in ["fine_electrical","coarse_electrical","fine_coupon_electrical","coarse_coupon_electrical"]:
		return ["Two-terminal DC contact resistance test","Apply modeled 1 V to the selected retained fraction or coupon; measure ohms.","Packing and contacts confound comparison; not bulk conductivity."]
	if id in ["fine_thermal","coarse_thermal"]:
		return ["Controlled heat-pulse test","Apply a modeled 10 J pulse; observe temperature rise in K.","Not DSC; normalize for mass, and do not infer intrinsic heat capacity."]
	if id in ["compact_fine","compact_coarse"]:
		return ["Powder compaction","Form a modeled test coupon while conserving mass.","Processing, not an analytical assay; coupon properties require new measurements."]
	if id.begins_with("form_") or id.begins_with("install_"):
		return ["Manufacturing / installation","Complete the native recipe or install earned hardware.","Not an analytical assay; follow the native prerequisites."]
	return []
static func describe(id: String) -> String:
	var m:=method(id)
	if m.is_empty():
		return ""
	return "METHOD REFERENCE | "+String(m[0])+"\nPrinciple: "+String(m[1])+"\nLimits: "+String(m[2])+"\nSimulation: simplified modeled capability; native state determines availability."
static func reference_text() -> String:
	var lines: Array[String]=["ANALYTICAL METHOD REFERENCE","Educational references do not unlock equipment or evidence. XRF has a native qualitative prototype; other advanced methods are NOT IMPLEMENTED."]
	for m in FUTURE:
		lines.append("%s - %s\n%s\nLimits: %s"%m)
	return "\n\n".join(lines)
