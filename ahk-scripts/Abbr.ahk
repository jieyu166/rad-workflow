::rt::right
::lt::left
:O:sup::superior
:O:inf::inferior
:O:ant::anterior 
:O:post.::posterior
:O:susp::suspect
:O:bil::bilateral
:O:fu;::follow up.
:O:br;::breast
:O:lc::Limited change.
:O:olc::
HotstringMenuV("A","MenuShortcut","Otherwise limited change.","Overall limited change.")
return
:O:ou::Otherwise unremarkable. 
:O:ln;::
HotstringMenuV("A","MenuShortcut"
    ,"lymph node"
    ,"Visible LNs short axis <1cm."
    ,""
    ,"BRK"
    ,"solid nodule","subsegmental airway nodule"
    ,"ground-glass nodule","part-solid nodule"
    ,"juxtapleural nodule")
return
:O:lap;::lymphadenopathy
:O:drain;::Drainage tube in situ. 


:O:---+::----------------------------------------------------------------------`r
:O:===+::======================================================================`r

;============================================================================================
; MSK
;============================================================================================
:O:spon::Grade I spondylolisthesis of _ ;on _.
:O:retro::Mild retrolisthesis of _ ;on _.
:O:acl::anterior cruciate ligament (ACL)
:O:pcl::posterior cruciate ligament (PCL)
:O:mcl::medial collateral ligament (MCL)
:O:lcl::lateral collateral ligament (LCL)
:O:tlsj::Transitional lumbosacral junction, type _.
:O:acj::acromio-clavicular joint
:O:ghj::glenohumeral joint
:O:ac::acromio-clavicular
:O:gh::gleno-humeral
:O:fai::femoroacetabular impingement (FAI)
:O:ifi::ischiofemoral impingement (IFI)
:O:ddd::degenerative disc disease
:O:djd::degenerative joint disease
:O:dsn::disc space narrowing.
:O:avn::avascular necrosis
:O:mcp::metacarpophalangeal (MCP)
:O:mtp::metatarsophalangeal(MTP)
:O:pip::proximal interphalangeal (PIP)
:O:dip::distal interphalangeal (DIP)
:O:ip:: interphalangeal (PIP, DIP)
:O:cmc::carpometacarpal (CMC)
:O:mp::
HotstringMenuV("A","MenuShortcut","middle phalanx","metacarpophalangeal (MCP)","metatarsophalangeal(MTP)")
return
:O:oa;::
HotstringMenuV("A","MenuShortcut","osteoarthritis (OA)","OA", "Mild both hips osteoarthritis (OA)","Osteoarthritis (OA) of visible interphalangeal (PIP, DIP) joints.","Basal joint osteoarthritis (OA)","Bilateral shoulder osteoarthritis (OA)")
return

:O:oci::osteitis condensans ilii
:O:ocp::osteitis condensans pubis
:O:opll::ossification of posterior longitudinal ligament (OPLL)
:O:oall::ossification of anterior longitudinal ligament (OALL)
:O:as;::ankylosing spondylitis (AS)
:O:ho::heterotopic ossification 
:O:rct;::rotator cuff tear
:O:crct::chronic rotator cuff tear
:O:sai::subacromial impingement
:O:cfr::compression fracture
:O:mvc::multiple vertebral collapse.
::fr.::fracture
:O:fr;::
HotstringMenuV("A","MenuShortcut"
    ,"fracture."
    ,"old fracture with _ deformity."
    ,"old fracture with _ deformity and _ degenerative change."
    ,"old fracture."
    ,"BRK"
    ,"compression fracture."
    ,"healing fracture."
    ,"pathologic fracture."
    ,"Nondisplaced fracture."
    ,"stress fracture."
    ,"avulsion fracture.")
return
:O:olf;::old fracture
:O:sub;::subluxation.
:O:dp::distal phalanx
:O:pp::proximal phalanx
:O:dish;::Diffuse idiopathic skeletal hyperostosis (DISH)
:O:cla::clavicular
:O:clav::clavicular
:O:sca;::scapular
:O:pat::
HotstringMenuV("A","MenuShortcut","patella alta","patella baja","patellar fracture","patellar","Mild patellar tilting.")
return
:O:if;::internal fixation
:O:ss;::supraspinatus
:O:is;::infraspinatus
:O:genu;::
HotstringMenuV("A","MenuShortcut","Genu valgus","Genu varum")
return
:O:uv;::
HotstringMenuV("A","MenuShortcut","Positive ulnar variance","Negative ulnar variance","Positive ulnar variance, prdisposing to ulnar impaction syndrome.")
return
:O:sts;::Soft tissue swelling.
:O:stl;::Soft tissue laceration.



;============================================================================================
; GI, GU
;============================================================================================

:O:uvj::ureterovesical junction(UVJ)
:O:upj::ureteropelvic junction(UPJ)
:O:esrd::end-stage renal disease(ESRD)
:O:capd::continuous ambulatory peritoneal dialysis(CAPD)
:O:gist::gastrointestinal stromal tumor(GIST)
:O:fnh::focal nodular hyperplasia(FNH)
:O:uc::urothelial carcinoma(UC)
:O:crpd::chronic renal parenchyma disease.
:O:clpd::chronic liver parenchyma disease.
:O:lpd::liver parenchyma disease.
:O:bso::bilateral salpingo-oophorectomy
:O:pel::Pelvic phleboliths.
:O:aml::
HotstringMenuV("A","MenuShortcut","angiomyolipoma","adrenal myelolipoma")
return
:O:eso;::
HotstringMenuV("A","MenuShortcut","Mild esophagitis.","esophageal wall thickening")
return
:O:int::Interval _ double J removal.
:O:iud::IUD in pelvic cavity. 


;============================================================================================
; Neuro
;============================================================================================

::sae::subcortical arteriosclerotic encephalopathy(SAE)
::sdh::subdural hemorrhage(SDH)
::sah::subarachnoid hemorrhage(SAH)
::dai::diffuse axonal injury(DAI)
::sov::Superior ophthalmic vein
::ctsae::- Periventricular low density change around bilateral lateral ventricle may be due to leukoarosis, subcortical arteriosclerotic encephalopathy (SAE) or others.

;============================================================================================
; CV, Chest
;============================================================================================
:O:pau::penetrating atherosclerotic ulcer
:O:ild::interstitial lung disease 
:O:cvc;::central venous catheter(CVC)
::av;::aortic valvular
::mv;::mitral valvular _annulus
::amv;::aortic, mitral valvular
:O:fa;::
HotstringMenuV("A","MenuShortcut","focal atelectasis.","BRK","fibroadenoma","FA","focal asymmetry","FA or other.")
return
:O:ggo::ground-glass opacity
:O:api;::Bilateral apical pleural thickening.
:O:aah;::atypical adenomatous hyperplasia
:O:aas;::adenocarcinoma in situ
:O:mia;::minimally invasive adenocarcinoma

:O:clip;::Clips at _RUQ abdomen.

:O:meta;::
HotstringMenuV("A","MenuShortcut", "Bilateral lung metastases","Suspect lung metastases","BRK")
return

:O:ate;::
HotstringMenuV("A","MenuShortcut"
    ,"atelectasis"
    ,"atelectasis in _"
    ,"focal atelectasis."
    ,"nodular atelectasis", "cicatrisation atelectasis"
    ,"subsegmental atelectasis")
return

:O:pna;::pneumonia
:O:ele;::Elevated _LtRt hemidiaphragm.


:O:ca;::
HotstringMenuV("A","MenuShortcut"
    ,"Calcified granulomas in both lungs"
    ,"calcified granuloma"
    ,"Calcified tendinitis in _"
    ,"calcified tendinitis"
    ,"BRK", "calcification", "calcifications"
    ,"dystrophic calcification","Dystrophic calcification in _."
	,"parenchymal calcification"
    ,"chondrocalcinosis/CPPD"
	,"Valvular calcification"
    ,"BRK"
    ,"Calcified LN(s) in _"
    ,"Calcified mediastinal LNs, suspect old inflammatory changes"
    ,"pleural calcifications"
    ,"Prostate calcifications"
    ,"Prostate calcifications, est. volume about _ cc."
    ,"BRK"
    ,"Pelvic phleboliths."
    ,"Calcified uterine fibroid(s)."
    ,"Splenic calcification(s)."
	,"BRK","microcalcification")
return

:O:cpfe;::combined pulmonary fibrosis and emphysema(CPFE) 
:O:ila;:: interstitial lung abnormality(ILA)


;============================================================================================
; Neck
;============================================================================================

:O:th;::
HotstringMenuV("A","MenuShortcut","Bilateral thyroid nodules","Suspect bilateral thyroid nodules","Suggest thyroid US follow up.","Suspect {LtRt} thyroid nodule.")
return
