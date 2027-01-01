let seed=34
const rand=()=> (seed=seed*16807%2147483647)/2147483647
const repeat=(n,f)=>Array.from({length:n},(_,i)=>f(i)).join('')
document.querySelector('#scene').innerHTML=`<svg viewBox="0 0 1080 196" preserveAspectRatio="none">
<defs><filter id="paper"><feTurbulence baseFrequency=".54" numOctaves="3" stitchTiles="stitch"/></filter></defs>
<circle cx="717" cy="80" r="46" fill="#e99161"/>
<path fill="#cad8c8" d="M333 138Q480 115 535 126L605 103 632 109 673 94 722 121 815 103 1080 62V196H256Z"/>
<path fill="#87afa4" d="M362 151L496 143 580 133 616 116 680 136 773 116 1080 88V196H344Z"/>
<path fill="#528b83" d="M344 196L487 148 605 142 631 133 658 138 1080 131V196Z"/>
${repeat(185,()=>`<path stroke="#e6e8cd" opacity=".7" stroke-width="${rand()*1.6}" d="M${470+rand()*447} ${148+rand()*50}h${rand()*65}"/>`)}
<path fill="#264f49" d="M648 196L708 178 750 171 775 149 824 144 855 119 899 126 945 99 1080 116V196Z"/>
<path fill="#64846a" d="M740 176L782 141 828 133 848 118 904 122 998 90 910 156 866 135Z"/>
<g fill="#143b36">${repeat(64,()=>{let x=945+rand()*145,y=126-rand()*20,h=(x-906)*(.25+rand()*.45);return `<path transform="translate(${x} ${y}) scale(${h/90})" d="M0 -90L-10 -55H-6L-16 -29H-10L-23 0H21L10 -29H15L6 -55H10Z"/>`})}
<path d="M810 196L907 161 945 120 1080 86V196Z"/>
<path fill="#fff6d9" d="M854 126L864 52H882L893 124Z"/><path fill="#a2afa1" d="M875 52H882L893 124H879Z"/>
<path d="M858 50H888L884 56H862ZM862 48V33H884V48ZM858 33L873 23 888 33ZM872 19H874V25H872ZM871 68H875V77H871ZM870 93H875V101H870ZM867 126V111H876V126"/>
<path fill="#ffcf72" d="M865 36H870V47H865ZM872 36H878V47H872Z"/>
<path fill="#fff3d4" d="M888 125V103H929V125Z"/><path fill="#ad5038" d="M884 105L896 90H920L934 105Z"/><path d="M899 125V111H905V125M914 111H922V119H914Z"/>
</g>
${repeat(8,()=>`<path transform="translate(${540+rand()*152} ${37+rand()*53}) scale(${rand()+.45})" d="M-8 -3Q-2 -3 0 1Q2 -4 9 -5" fill="none" stroke="#244a43" stroke-width="1.5"/>`)}
<rect width="100%" height="100%" filter="url(#paper)" opacity=".20"/></svg>`
