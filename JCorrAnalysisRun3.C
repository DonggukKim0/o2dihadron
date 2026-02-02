#include <cmath>
#include <fstream>
//root includes
#include <TFile.h>
#include <TChain.h>
#include <TClonesArray.h>
#include <TH1F.h>
#include <TH2F.h>
#include <TH3F.h>
#include <TMath.h>
#include <TString.h>
#include <TStopwatch.h>
#include <iostream>
#include <vector>
// O2 Framework includes
#include <Framework/HistogramSpec.h>
#include <Framework/StringHelpers.h>
// Common O2 includes
#include "Common/Core/CorrelationContainer.h"
// Local includes
#include "src/AliJBaseEventHeader.h"
#include "src/AliJBaseTrack.h"

using namespace o2;
using namespace o2::framework;
using std::cout;
using std::cerr;
using std::endl;

float CalculateDeltaPhi(float phi1, float phi2) {
  float deltaPhi = phi1 - phi2;

  if (deltaPhi < -TMath::Pi() / 2.0)
    deltaPhi += 2 * TMath::Pi();
  if (deltaPhi > 3 * TMath::Pi() / 2.0)
    deltaPhi -= 2 * TMath::Pi();

  return deltaPhi;
}

int FindMultiplicityBin(int multiplicity, const std::vector<double> &binEdges) {
  for (size_t i = 0; i < binEdges.size() - 1; ++i) {
    if (multiplicity >= binEdges[i] && multiplicity < binEdges[i + 1]) {
      return i; 
    }
  }
  return -1; 
}


float triggerWeight = 1.0;
double posZ = 0.0;
double magField = 0;
double eventWeight = 1.0;

TH1F *hpT = new TH1F("pt", "", 100, 0, 10);
TH1F *hphi = new TH1F("phi", "", 100, 0.0, 2 * TMath::Pi());
TH1F *heta = new TH1F("eta", "", 100, -3.0, 3.0);
TH1F *hmult = new TH1F("multiplicity", "", 100, 0.0, 2500);
TH1F *hdeltaPhi = new TH1F("deltaPhi", "", 100, -TMath::TwoPi(), TMath::TwoPi());

TH2F *histS;
TH2F *histB;

template <CorrelationContainer::CFStep step, typename TTarget,
          typename TTracks1, typename TTracks2>
void fillCorrelations(TTarget target, TTracks1 &tracks1, TTracks2 &tracks2,
                      float multiplicity, float posZ, int magField,
                      float eventWeight, bool cfgMassAxis, bool cfgPtOrder) {
  for (Int_t i = 0; i < tracks1.GetEntriesFast(); i++) {
    AliJBaseTrack *trk1 = static_cast<AliJBaseTrack *>(tracks1.At(i));
    if (!trk1) continue;
 
    if (cfgMassAxis) {
      target->getTriggerHist()->Fill(step, trk1->Pt(), multiplicity, posZ, trk1->M(), triggerWeight);
                                     
    } else {
      target->getTriggerHist()->Fill(step, trk1->Pt(), multiplicity, posZ, triggerWeight);
    }

    for (Int_t j = 0; j < tracks2.GetEntriesFast(); j++) {
      AliJBaseTrack *trk2 = static_cast<AliJBaseTrack *>(tracks2.At(j));
      if (!trk2) continue; 
      if (&tracks1 == &tracks2 && i == j) continue; // Avoid self-correlation: if tracks1 and tracks2 are the same array, skip when i == j
      // if (cfgMassAxis && trk2->GetLabel() == trk1->GetStatus()) continue; //do not correlate with 2nd daughter
      if (cfgPtOrder != 0 && trk2->Pt() > trk1->Pt()) continue; // ensures that pt(trig) > pt(assoc)

      float associatedWeight = triggerWeight;

      float deltaPhi = CalculateDeltaPhi(trk1->Phi(), trk2->Phi());
      hdeltaPhi->Fill(deltaPhi);
      if (cfgMassAxis) {
        target->getPairHist()->Fill(step, trk1->Eta() - trk2->Eta(), trk2->Pt(), trk1->Pt(), multiplicity, deltaPhi, posZ, trk1->M(), associatedWeight);
      } else {
        target->getPairHist()->Fill(step, trk1->Eta() - trk2->Eta(), trk2->Pt(), trk1->Pt(), multiplicity, deltaPhi, posZ, associatedWeight);
      }
      TString name = target->GetName();
      if(name.EqualTo("sameEvent")) histS->Fill(trk1->Eta() - trk2->Eta(), deltaPhi);
      else if(name.EqualTo("mixedEvent")) histB->Fill(trk1->Eta() - trk2->Eta(), deltaPhi);
    }
  }
}

void JCorrAnalysisRun3(TString inputfile = "input_trees.txt",
                       TString outputfile = "correlation_hist", const int cfgNoOfMixedEvents = 5,
                       const bool cfgPtOrder = 0, const bool cfgMassAxis = false, const int cfgUseTrueD0 = 0,
                       const TString model = "WS", const int cfgDeltaEtaBins = 120, const int cfgDeltaPhiBins = 72) {

  cout<<"Running with cfgNoOfMixedEvents = "<<cfgNoOfMixedEvents<<", cfgPtOrder = "<<cfgPtOrder<<
  ",cfgMassAxis = "<<cfgMassAxis<<", cfgUseTrueD0 = "<<cfgUseTrueD0<<endl;
  cout<<"Input file list at: "<<inputfile<<", Output file: "<<outputfile<<", model = "<<model<<endl;
  cout<<"Delta Eta bins = "<<cfgDeltaEtaBins<<", Delta Phi bins = "<<cfgDeltaPhiBins<<endl;

  if(cfgMassAxis){
      cout<<"********D0 analysis********"<<endl;
    }
    else{
      cout<<"********Hadron analysis********"<<endl;
    }

  // Read file list from text file
  TChain *jTree = new TChain("jTree");  // Tree is in JCIaa directory
  // TChain *jTree = new TChain("JCIaa/jTree");  // Tree is in JCIaa directory

  // Read the file list
  std::ifstream fileList(inputfile.Data());
  if (!fileList.is_open()) {
    cerr << "Error: Cannot open file list " << inputfile << endl;
    return;
  }

  std::string line;
  Long64_t nFiles = 0;
  while (std::getline(fileList, line)) {
    if (line.empty() || line[0] == '#') continue; // Skip empty lines and comments
    TString filename = line;
    filename = filename.Strip(TString::kBoth); // Remove whitespace
    if (!filename.IsNull()) {
      jTree->Add(filename);
      nFiles++;
    }
  }
  fileList.close();

  if(nFiles == 0) {
    cerr << "Error: No files found in " << inputfile << endl;
    return;
  }

  cout << "Added " << nFiles << " files to chain from JCIaa directory" << endl;

  TClonesArray *event = new TClonesArray("AliJBaseEventHeader");
  TClonesArray *trackList = new TClonesArray("AliJBaseTrack");

  jTree->SetBranchAddress("JEventHeaderList", &event);
  jTree->SetBranchAddress("JTrackList", &trackList);

  TClonesArray *inputListHadron = new TClonesArray("AliJBaseTrack");
  TClonesArray *inputListD0 = new TClonesArray("AliJBaseTrack");

  // // load the cuts and settings for fillcorrelation1.0, 2.0,
  const std::vector<double> pTTrig = {1.0, 2.0, 3.0, 4.0, 8.0, 15.0};
  const std::vector<double> pTAssoc = {1.0, 2.0, 3.0, 4.0, 8.0, 15.0};
  const std::vector<double> multWS = {0.0, 10000.0}; //100, 60, 40, 30, 20, 10, 0 <-- FT0M nCh cuts for centrality bins
  // const std::vector<double> multWS = {0.0, 38.5, 128.5, 183.5, 261.5, 3000.0}; //100, 60, 40, 30, 20, 10, 0 <-- FT0M nCh cuts for centrality bins
  const std::vector<double> multAC = {0.0, 68.5, 149.5, 210.5, 292.5, 2000.0};
  const double TrackEtaCut = 0.8; //required for finite bin corrections, see correlationcontainer.cxx (getSumOfRatios)
  // const std::vector<double> multWS = {0.0, 2000.0}; 
  // const std::vector<double> multAC = {0.0, 2000.0};
  const std::vector<double> mult = model.EqualTo("WS") ? multWS : multAC;
  const std::vector<double> pTeff = {0.5,  0.6, 0.7,  0.8, 0.9,  1.0, 1.25, 1.5,
                                     1.75, 2.0, 2.25, 2.5, 2.75, 3.0, 3.25, 3.5,
                                     3.75, 4.0, 4.5,  5.0, 6.0,  7.0, 8.0};
  const std::vector<double> invMassbins = {1.66, 1.68, 1.7, 1.72, 1.74, 1.76, 1.78, 1.8, 1.82,
                                          1.84, 1.86, 1.88, 1.9, 1.92, 1.94, 1.96, 1.98, 2.0, 2.02, 2.04, 2.06};

  // Initialize histograms with configurable bin numbers
  histS = new TH2F("histS","Same Events; #Delta#eta; #Delta#phi",cfgDeltaEtaBins,-4.8,4.8,cfgDeltaPhiBins,-TMath::Pi()/2,3*TMath::Pi()/2); 
  histB = new TH2F("histB","Background Events; #Delta#eta; #Delta#phi",cfgDeltaEtaBins,-4.8,4.8,cfgDeltaPhiBins,-TMath::Pi()/2,3*TMath::Pi()/2);

  const AxisSpec axisDeltaEta(cfgDeltaEtaBins, -2.0, 2.0, "deltaeta");
  const AxisSpec axisDeltaPhi(cfgDeltaPhiBins, -TMath::Pi() / 2.0, 3 * TMath::Pi() / 2.0, "deltaphi");
  const AxisSpec axisPtTrigger(pTTrig, "pttrig");
  const AxisSpec axisPtAssoc(pTAssoc, "ptassoc");
  const AxisSpec axisMultiplicity(mult, "mult");
  const AxisSpec axisVertex(1, -7, 7, "z vertex");
  const AxisSpec axisEtaEfficiency(1, -1.0, 1.0, "eta eff");
  const AxisSpec axisPtEfficiency(1, 0.1, 10.0, "pt eff");
  const AxisSpec axisVertexEfficiency(1, -10.0, 10.0, "z vtx eff");
  const AxisSpec axisInvMass(invMassbins, "m (GeV/c^2)");

  std::vector<AxisSpec> corrAxis = {{axisDeltaEta},  {axisPtAssoc},
                                    {axisPtTrigger}, {axisMultiplicity},
                                    {axisDeltaPhi},  {axisVertex}};
  std::vector<AxisSpec> effAxis = {
      {axisEtaEfficiency}, {axisPtEfficiency}, {axisVertexEfficiency}};
  
  std::vector<AxisSpec> userAxis;
  std::vector<AxisSpec> userMixingAxis;

  if (cfgMassAxis) {
    userAxis = {{axisInvMass}};
    userMixingAxis = {{axisInvMass}};
  }

  CorrelationContainer *same = new CorrelationContainer(
      "sameEvent", "sameEvent", corrAxis, effAxis, userAxis);
  CorrelationContainer *mixed = new CorrelationContainer(
      "mixedEvent", "mixedEvent", corrAxis, effAxis, userMixingAxis);

  cout<<"Setting track eta cut to be: "<<TrackEtaCut<<endl;      
  same->setTrackEtaCut(TrackEtaCut);
  mixed->setTrackEtaCut(TrackEtaCut);

  TH3F* invMass = new TH3F("invMass", "", invMassbins.size()-1, invMassbins.data(), pTTrig.size()-1, pTTrig.data(), mult.size()-1, mult.data());

  Long64_t numberEvents = jTree->GetEntries(); // < 2000000 ? jTree->GetEntries() : 2000000;
  cout<<"Total number of events: "<<numberEvents<<endl;
  int ieout = numberEvents / 20 > 1 ? numberEvents / 20 : 1;
  int EventCounter = 0;

  //++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++
  // Loop over all events
  //++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++
  TStopwatch timer;
  timer.Start();

  // Add event mixing buffer
  const int MIXING_POOL_SIZE = 200;
  std::vector<std::vector<TClonesArray*>> eventPool; // Changed to 2D vector for multiplicity bins
  eventPool.resize(mult.size() - 1); // Initialize pools for each multiplicity bin

  for (Long64_t evt = 0; evt < numberEvents; evt++) {
    if (evt % ieout == 0) {
      cout << "Processing: " << int(float(evt) / numberEvents * 100) << "%"
           << endl;
    }

    event->Clear();
    trackList->Clear();
    jTree->GetEntry(evt);

    AliJBaseEventHeader *hdr = (AliJBaseEventHeader *)event->At(0);
    if(!hdr) {
      cerr<<"Event header not found at event "<<evt<<endl;
      continue;
    }
    // int multiplicity = hdr->GetXVertexMC(); //NchMid
    int multiplicity = trackList->GetEntriesFast(); //NchFT0M
    // Debug output per event; keep on its own line for readability
    printf("Event %lld: Multiplicity = %d\n", evt, multiplicity);
    // int multiplicity = hdr->GetYVertexMC(); //NchFT0M
    int multiplicityBin = FindMultiplicityBin(multiplicity, mult);
    hmult->Fill(multiplicity);

    if (multiplicityBin < 0 || multiplicityBin >= mult.size() - 1) {
        cerr << "Multiplicity bin out of range" << endl;
        continue;
    }

    // Same event correlations
    // if(trackList) trackList->Clear();
    if(inputListHadron) inputListHadron->Clear();
    if(inputListD0) inputListD0->Clear();

    // Fill single-particle histograms
    for (Int_t i = 0; i < trackList->GetEntriesFast(); i++) {
      AliJBaseTrack *track = static_cast<AliJBaseTrack *>(trackList->At(i));
      if(!track) continue;
      if(abs(track->Eta()) > 0.8 || track->Pt()<1.0) continue;
      if(cfgMassAxis && abs(track->GetID()) == 421){
        if(cfgUseTrueD0 == 0) { 
            cerr<<"cfgMassAxis = true, cfgUseTrueD0 should be 1 (D0-Prompt) or 2 (D0-Nonprompt) or 3 (D0-All), please abort and check the input"<<endl; 
            exit(1);
        }
        if(cfgUseTrueD0 == 1 && track->GetParticleType() != 1) continue;  // Prompt only
        if(cfgUseTrueD0 == 2 && track->GetParticleType() != 2) continue;  // Nonprompt only
        if(cfgUseTrueD0 == 3 && track->GetParticleType() <=0) continue;  // All true D0
        new ((*inputListD0)[inputListD0->GetEntriesFast()]) AliJBaseTrack(*track);
        invMass->Fill(track->M(), track->Pt(), multiplicity);
      }
      // if(track->GetParticleType() != -1) continue;
      new ((*inputListHadron)[inputListHadron->GetEntriesFast()]) AliJBaseTrack(*track);
      hpT->Fill(track->Pt());
      hphi->Fill(track->Phi() < 0 ? track->Phi() + 2 * TMath::Pi() : track->Phi());
      heta->Fill(track->Eta());
    }

    // Same event correlations
    same->fillEvent(multiplicity, CorrelationContainer::kCFStepReconstructed);
    if(cfgMassAxis){
      fillCorrelations<CorrelationContainer::kCFStepReconstructed>(
          same, *inputListD0, *inputListHadron, multiplicity, posZ, magField,
          eventWeight, cfgMassAxis, cfgPtOrder);
    }
    else{
      fillCorrelations<CorrelationContainer::kCFStepReconstructed>(
          same, *inputListHadron, *inputListHadron, multiplicity, posZ, magField,
          eventWeight, cfgMassAxis, cfgPtOrder);
    }
    EventCounter++;
    
    trackList->Clear();

    int countMixedEvents(0);
    // Mixed event correlations
    if (inputListHadron->GetEntriesFast() > 0) {  // Only store events with tracks
        // Mix with stored events if we have events in the pool
        auto& multBinPool = eventPool[multiplicityBin];
        
        // Do mixing if we have events in the pool
        if(multBinPool.size() > 0) {
            for (auto& pastEvent : multBinPool) {
                if(!pastEvent || pastEvent->GetEntriesFast() == 0) continue;  // Skip empty events
                if(countMixedEvents >= cfgNoOfMixedEvents) break;
                
                mixed->fillEvent(multiplicity, CorrelationContainer::kCFStepReconstructed);
                if(cfgMassAxis){
                    fillCorrelations<CorrelationContainer::kCFStepReconstructed>(
                        mixed, *inputListD0, *pastEvent, multiplicity, posZ, magField,
                        eventWeight, cfgMassAxis, cfgPtOrder); 
                }
                else{
                    fillCorrelations<CorrelationContainer::kCFStepReconstructed>(
                        mixed, *inputListHadron, *pastEvent, multiplicity, posZ, magField,
                        eventWeight, cfgMassAxis, cfgPtOrder);
                }
                countMixedEvents++;
            }
        }

        // Update event pool
        if (multBinPool.size() >= MIXING_POOL_SIZE) {
            delete multBinPool.front();  // Clean up oldest event
            multBinPool.erase(multBinPool.begin());
        }
        
        // Clone the current event before storing
        TClonesArray* eventCopy = (TClonesArray*)inputListHadron->Clone();  
        multBinPool.push_back(eventCopy);
    }
  }

  // Clean up event pools
  for (auto& multBinPool : eventPool) {
    for (auto* event : multBinPool) {
      delete event;
    }
  }
  histS->Sumw2();
  histB->Sumw2();

  auto histSame = (TH2F*)histS->Clone("histSame");
  histSame->Divide(histB);
  auto *histSameProjectionPhi = (TH1F*)histSame->ProjectionY("histSameProjectionPhi", 1, -1);

  TH1F *histSameProjY = (TH1F*)histS->ProjectionY("histSameProjY", 1, -1);
  TH1F *histBProjY = (TH1F*)histB->ProjectionY("histBProjY", 1, -1);
  histSameProjY->Sumw2();
  histBProjY->Sumw2();
  
  TH1F *histSamePhiClone = (TH1F*)histSameProjY->Clone("histSamePhiClone");
  histSamePhiClone->Divide(histBProjY);
  
  // save and exit
  outputfile += ".root";
  TFile *pfo = new TFile(outputfile.Data(), "recreate");
  pfo->mkdir("correlation-task");
  pfo->cd("correlation-task");
  same->Write();
  mixed->Write();
  hmult->Write();
  hpT->Write();
  hphi->Write();
  heta->Write();
  hdeltaPhi->Write();
  invMass->Write();
  histS->Write();
  histB->Write();
  histSameProjY->Write();
  histBProjY->Write();
  histSameProjectionPhi->Write();
  histSamePhiClone->Write();
  
  // outputfile->Close();

  timer.Print();

  cout << "Total Number of Event scanned from input = " << numberEvents << endl;
  cout << "Total Number of Event used for analysis  = " << EventCounter << endl;
  cout << "All files properly closed. Good Bye!" << endl;

  // At the end of the function, add proper cleanup
  delete same;
  delete mixed;
  // delete trackList;
  // delete dmg;
  pfo->Close();
  delete pfo;
}

int main(int argc, char** argv) {
    TString inputfile = "input_trees.txt";
    TString outputfile = "corr-hist";

    int cfgNoOfMixedEvents = 5;
    bool cfgPtOrder = true;
    bool cfgMassAxis = false;
    int cfgUseTrueD0 = 0;
    int cfgDeltaEtaBins = 120;
    int cfgDeltaPhiBins = 72;

    TString model = "WS";

    // Allow command line arguments to override defaults
    if (argc > 1) inputfile = argv[1];
    if (argc > 2) outputfile = argv[2];
    if (argc > 3) cfgNoOfMixedEvents = atoi(argv[3]);
    if (argc > 4) cfgPtOrder = atoi(argv[4])==1 ? true : false;
    if (argc > 5) cfgMassAxis = atoi(argv[5])==1 ? true : false;
    if (argc > 6) cfgUseTrueD0 = atoi(argv[6]);
    if (argc > 7) model = argv[7];
    if (argc > 8) cfgDeltaEtaBins = atoi(argv[8]);
    if (argc > 9) cfgDeltaPhiBins = atoi(argv[9]);
    
    JCorrAnalysisRun3(inputfile, outputfile, cfgNoOfMixedEvents, cfgPtOrder, cfgMassAxis, cfgUseTrueD0, model, cfgDeltaEtaBins, cfgDeltaPhiBins);
    return 0;
}
